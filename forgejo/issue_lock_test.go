// Copyright 2024 The Forgejo Authors. All rights reserved.
// Use of this source code is governed by a MIT-style
// license that can be found in the LICENSE file.

package forgejo

import (
	"log"
	"testing"

	"github.com/denkhaus/forgejo-sdk/forgejo/v2/models"
	"github.com/stretchr/testify/require"
)

// TestIssueLockV17 exercises issue conversation locking (Forgejo v17+).
// Server semantics (verified against 17.0.2): the lock reason is REQUIRED
// (empty reason -> 422), re-locking a locked issue conflicts (409), and
// unlocking an unlocked issue is an error.
func TestIssueLockV17(t *testing.T) {
	log.Println("== TestIssueLockV17 ==")
	c := newTestClient()
	repo, err := createTestRepo(t, "v17-lock-repo", c)
	require.NoError(t, err)

	issue := createTestIssue(t, c, repo.Name, "lock-target", "", nil, nil, 0, nil, false, false)
	require.NotNil(t, issue)
	owner := repo.Owner.UserName

	// lock a non-existent issue -> error
	_, err = c.LockIssue(owner, repo.Name, 999999, models.IssueLockOption{Reason: "off-topic"})
	require.Error(t, err)

	// Forgejo 17 requires a reason — an empty one is rejected (422)
	_, err = c.LockIssue(owner, repo.Name, issue.Index, models.IssueLockOption{})
	require.Error(t, err)

	// lock with a reason
	_, err = c.LockIssue(owner, repo.Name, issue.Index, models.IssueLockOption{Reason: "off-topic"})
	require.NoError(t, err)

	// re-locking a locked issue conflicts (409)
	_, err = c.LockIssue(owner, repo.Name, issue.Index, models.IssueLockOption{Reason: "spam"})
	require.Error(t, err)

	// unlock
	_, err = c.UnlockIssue(owner, repo.Name, issue.Index)
	require.NoError(t, err)

	// unlock again -> error
	_, err = c.UnlockIssue(owner, repo.Name, issue.Index)
	require.Error(t, err)

	// unlock a non-existent issue -> error
	_, err = c.UnlockIssue(owner, repo.Name, 999999)
	require.Error(t, err)
}
