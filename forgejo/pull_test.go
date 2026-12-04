// Copyright 2024 The Forgejo Authors. All rights reserved.
// Use of this source code is governed by a MIT-style
// license that can be found in the LICENSE file.

// Copyright 2020 The Gitea Authors. All rights reserved.
// Use of this source code is governed by a MIT-style
// license that can be found in the LICENSE file.

package forgejo

import (
	"log"
	"testing"
	"time"

	"github.com/denkhaus/forgejo-sdk/forgejo/v2/models"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestPull(t *testing.T) {
	log.Println("== TestPull ==")
	c := newTestClient()
	user, _, err := c.GetMyUserInfo()
	require.NoError(t, err)

	repoName := "repo_pull_test"
	forkOrg := "ForkOrg"
	if !preparePullTest(t, c, repoName, forkOrg) {
		return
	}

	// ListRepoPullRequests list PRs of one repository
	pulls, _, err := c.ListRepoPullRequests(user.UserName, repoName, ListPullRequestsOptions{})
	require.NoError(t, err)
	assert.Empty(t, pulls)

	pullUpdateFile, _, err := c.CreatePullRequest(c.username, repoName, CreatePullRequestOption{
		Base:  "main",
		Head:  forkOrg + ":overwrite_licence",
		Title: "overwrite a file",
	})
	require.NoError(t, err)
	assert.NotNil(t, pullUpdateFile)

	pullNewFile, _, err := c.CreatePullRequest(c.username, repoName, CreatePullRequestOption{
		Base:  "main",
		Head:  forkOrg + ":new_file",
		Title: "create a file",
	})
	require.NoError(t, err)
	assert.NotNil(t, pullNewFile)

	pullConflict, _, err := c.CreatePullRequest(c.username, repoName, CreatePullRequestOption{
		Base:  "main",
		Head:  forkOrg + ":will_conflict",
		Title: "this pull will conflict",
	})
	require.NoError(t, err)
	assert.NotNil(t, pullConflict)

	pulls, _, err = c.ListRepoPullRequests(user.UserName, repoName, ListPullRequestsOptions{})
	require.NoError(t, err)
	assert.Len(t, pulls, 3)

	diff, _, err := c.GetPullRequestDiff(c.username, repoName, pullUpdateFile.Index, PullRequestDiffOptions{
		Binary: true,
	})
	require.NoError(t, err)
	assert.True(t, len(diff) > 1100 && len(diff) < 1300)
	patch, _, err := c.GetPullRequestPatch(c.username, repoName, pullUpdateFile.Index)
	require.NoError(t, err)
	assert.Greater(t, len(patch), len(diff))

	commits, _, err := c.ListPullRequestCommits(c.username, repoName, pullUpdateFile.Index, ListPullRequestCommitsOptions{})
	require.NoError(t, err)
	if assert.Len(t, commits, 1) && assert.Len(t, commits[0].Files, 1) {
		assert.EqualValues(t, "LICENSE", commits[0].Files[0].Filename)
	}

	files, _, err := c.ListPullRequestFiles(c.username, repoName, pullUpdateFile.Index, ListPullRequestFilesOptions{})
	require.NoError(t, err)
	assert.Len(t, files, 1)
	file := files[0]
	assert.EqualValues(t, "LICENSE", file.Filename)
	assert.EqualValues(t, "changed", file.Status)
	assert.EqualValues(t, 3, file.Additions)
	assert.EqualValues(t, 18, file.Deletions)
	assert.EqualValues(t, 21, file.Changes)

	// test Update pull
	// preparePullTest's rapid CreateFile/UpdateFile chain races the
	// mergeable-status computation on sqlite (eventual consistency); poll until
	// Forgejo reports the PR mergeable before merging, otherwise the merge
	// intermittently fails on a not-yet-mergeable PR (CI #11/#13 green vs
	// #12/#14 flake, identical code).
	pr, _, err := c.GetPullRequest(user.UserName, repoName, pullUpdateFile.Index)
	require.NoError(t, err)
	deadline := time.Now().Add(10 * time.Second)
	for !pr.Mergeable && time.Now().Before(deadline) {
		time.Sleep(250 * time.Millisecond)
		pr, _, err = c.GetPullRequest(user.UserName, repoName, pullUpdateFile.Index)
		require.NoError(t, err)
	}

	// These expectations are about the *initial* state
	assert.False(t, pullUpdateFile.HasMerged)
	assert.True(t, pullUpdateFile.Mergeable)

	// Also check live value from server:
	assert.False(t, pr.HasMerged)
	assert.True(t, pr.Mergeable)

	// Try to merge — retry a few times: the mergeable poll above narrows the
	// sqlite eventual-consistency window, but the server can still race the
	// very first merge attempt (main's a5eca6d).
	var merged bool
	for i := 0; i < 10; i++ {
		merged, _, err = c.MergePullRequest(
			user.UserName,
			repoName,
			pullUpdateFile.Index,
			MergePullRequestOption{
				Style:   MergeStyleSquash,
				Title:   pullUpdateFile.Title,
				Message: "squash: " + pullUpdateFile.Title,
			},
		)
		require.NoError(t, err)
		if merged {
			break
		}
		// Small delay before retry
		_, _, _ = c.GetPullRequest(user.UserName, repoName, pullUpdateFile.Index)
	}
	assert.True(t, merged, "expected MergePullRequest to report merged == true")

	// Double-check via dedicated endpoint
	merged, _, err = c.IsPullRequestMerged(user.UserName, repoName, pullUpdateFile.Index)
	require.NoError(t, err)
	assert.True(t, merged, "expected IsPullRequestMerged to return true after merge")

	// Re-fetch PR to inspect post-merge state
	pr, _, err = c.GetPullRequest(user.UserName, repoName, pullUpdateFile.Index)
	require.NoError(t, err)
	assert.NotNil(t, pr)

	// These should stay the same
	assert.EqualValues(t, pullUpdateFile.Head.Name, pr.Head.Name)
	assert.EqualValues(t, pullUpdateFile.Base.Name, pr.Base.Name)

	// DO NOT rely on Base.Sha changing – Forgejo/Gitea semantics differ by version.
	// Instead assert on explicit merge state:
	assert.True(t, pr.HasMerged, "PR should be marked as merged in API response")

	// Guard against nil before dereferencing MergedCommitID
	if assert.NotNil(t, pr.MergedCommitID, "MergedCommitID should not be nil for merged PR") {
		assert.Len(t, pr.MergedCommitID, 40, "MergedCommitID should be a 40-char SHA1")
	}

	// test conflict pull
	pr, _, err = c.GetPullRequest(user.UserName, repoName, pullConflict.Index)
	require.NoError(t, err)
	assert.False(t, pr.HasMerged)
	assert.False(t, pr.Mergeable)
	merged, _, err = c.MergePullRequest(user.UserName, repoName, pullConflict.Index, MergePullRequestOption{
		Style:   MergeStyleMerge,
		Title:   "pullConflict",
		Message: "pullConflict Msg",
	})
	require.NoError(t, err)
	assert.False(t, merged)
	merged, _, err = c.IsPullRequestMerged(user.UserName, repoName, pullConflict.Index)
	require.NoError(t, err)
	assert.False(t, merged)
	pr, _, err = c.GetPullRequest(user.UserName, repoName, pullConflict.Index)
	require.NoError(t, err)
	assert.Empty(t, pr.MergedCommitID)
	assert.False(t, pr.HasMerged)

	state := StateClosed
	pr, _, err = c.EditPullRequest(user.UserName, repoName, pullConflict.Index, EditPullRequestOption{
		Title: "confl",
		State: &state,
	})
	require.NoError(t, err)
	assert.EqualValues(t, state, pr.State)

	pulls, _, err = c.ListRepoPullRequests(user.UserName, repoName, ListPullRequestsOptions{
		State: StateClosed,
		Sort:  "leastupdate",
	})
	require.NoError(t, err)
	assert.Len(t, pulls, 2)

	// test get pull by base and head
	pr, _, err = c.GetPullRequestByBaseAndHead(user.UserName, repoName, "main", forkOrg+":new_file")
	require.NoError(t, err)
	assert.NotNil(t, pr)
	assert.Equal(t, "create a file", pr.Title)
}

func preparePullTest(t *testing.T, c *Client, repoName, forkOrg string) bool {
	_, _ = c.DeleteRepo(forkOrg, repoName)
	_, _ = c.DeleteRepo(c.username, repoName)
	_, _ = c.DeleteOrg(forkOrg)

	origRepo, err := createTestRepo(t, repoName, c)
	if !assert.NoError(t, err) { //nolint:testifylint
		return false
	}
	org, _, err := c.CreateOrg(CreateOrgOption{Name: forkOrg})
	require.NoError(t, err)
	forkRepo, _, err := c.CreateFork(origRepo.Owner.UserName, origRepo.Name, models.CreateForkOption{Organization: org.UserName})
	require.NoError(t, err)
	assert.NotNil(t, forkRepo)

	mainLicense, _, err := c.GetContents(forkRepo.Owner.UserName, forkRepo.Name, "main", "LICENSE")
	if !assert.NoError(t, err) || !assert.NotNil(t, mainLicense) { //nolint:testifylint
		return false
	}

	updatedFile, _, err := c.UpdateFile(forkRepo.Owner.UserName, forkRepo.Name, "LICENSE", UpdateFileOptions{
		FileOptions: FileOptions{
			Message:       "Overwrite",
			BranchName:    "main",
			NewBranchName: "overwrite_licence",
		},
		SHA:     mainLicense.SHA,
		Content: "Tk9USElORyBJUyBIRVJFIEFOWU1PUkUKSUYgWU9VIExJS0UgVE8gRklORCBTT01FVEhJTkcKV0FJVCBGT1IgVEhFIEZVVFVSRQo=",
	})
	if !assert.NoError(t, err) || !assert.NotNil(t, updatedFile) { //nolint:testifylint
		return false
	}

	newFile, _, err := c.CreateFile(forkRepo.Owner.UserName, forkRepo.Name, "WOW-file", CreateFileOptions{
		Content: "QSBuZXcgRmlsZQo=",
		FileOptions: FileOptions{
			Message:       "creat a new file",
			BranchName:    "main",
			NewBranchName: "new_file",
		},
	})
	if !assert.NoError(t, err) || !assert.NotNil(t, newFile) { //nolint:testifylint
		return false
	}

	conflictFile1, _, err := c.CreateFile(origRepo.Owner.UserName, origRepo.Name, "bad-file", CreateFileOptions{
		Content: "U3RhcnQgQ29uZmxpY3QK",
		FileOptions: FileOptions{
			Message:    "Start Conflict",
			BranchName: "main",
		},
	})
	if !assert.NoError(t, err) || !assert.NotNil(t, conflictFile1) { //nolint:testifylint
		return false
	}

	conflictFile2, _, err := c.CreateFile(forkRepo.Owner.UserName, forkRepo.Name, "bad-file", CreateFileOptions{
		Content: "V2lsbEhhdmUgQ29uZmxpY3QK",
		FileOptions: FileOptions{
			Message:       "creat a new file witch will conflict",
			BranchName:    "main",
			NewBranchName: "will_conflict",
		},
	})
	if !assert.NoError(t, err) || !assert.NotNil(t, conflictFile2) { //nolint:testifylint
		return false
	}

	return true
}
