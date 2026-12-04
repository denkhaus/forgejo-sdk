// Copyright 2024 The Forgejo Authors. All rights reserved.
// Use of this source code is governed by a MIT-style
// license that can be found in the LICENSE file.

package forgejo

import (
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"

	"github.com/denkhaus/forgejo-sdk/forgejo/v2/models"
)

// DeleteActionRun deletes a completed workflow run.
func (c *Client) DeleteActionRun(owner, repo string, runID int64) (*Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, err
	}
	status, resp, err := c.getStatusCode("DELETE", fmt.Sprintf("/repos/%s/%s/actions/runs/%d", owner, repo, runID), jsonHeader, nil)
	if err != nil {
		return resp, err
	}
	switch status {
	case http.StatusNoContent, http.StatusOK:
		return resp, nil
	case http.StatusNotFound:
		return resp, fmt.Errorf("repository or run not found")
	case http.StatusForbidden:
		return resp, fmt.Errorf("forbidden: permission denied")
	case http.StatusBadRequest:
		return resp, fmt.Errorf("bad request: run may not be completed")
	default:
		return resp, fmt.Errorf("unexpected Status: %d", status)
	}
}

// CancelActionRun cancels a pending or running workflow run.
func (c *Client) CancelActionRun(owner, repo string, runID int64) (*Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, err
	}
	status, resp, err := c.getStatusCode("POST", fmt.Sprintf("/repos/%s/%s/actions/runs/%d/cancel", owner, repo, runID), jsonHeader, nil)
	if err != nil {
		return resp, err
	}
	switch status {
	case http.StatusNoContent, http.StatusOK, http.StatusAccepted:
		return resp, nil
	case http.StatusNotFound:
		return resp, fmt.Errorf("repository or run not found")
	case http.StatusForbidden:
		return resp, fmt.Errorf("forbidden: permission denied")
	default:
		return resp, fmt.Errorf("unexpected Status: %d", status)
	}
}

// ListActionRunJobs lists the jobs of a workflow run.
func (c *Client) ListActionRunJobs(owner, repo string, runID int64) ([]*models.ActionRunJob, *Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, nil, err
	}
	jobs := make([]*models.ActionRunJob, 0)
	resp, err := c.getParsedResponse("GET", fmt.Sprintf("/repos/%s/%s/actions/runs/%d/jobs", owner, repo, runID), jsonHeader, nil, &jobs)
	return jobs, resp, err
}

// GetActionRunJob returns a single workflow run job, including its step list.
func (c *Client) GetActionRunJob(owner, repo string, jobID int64) (*models.ActionRunJob, *Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, nil, err
	}
	job := new(models.ActionRunJob)
	resp, err := c.getParsedResponse("GET", fmt.Sprintf("/repos/%s/%s/actions/jobs/%d", owner, repo, jobID), jsonHeader, nil, job)
	if err != nil {
		return nil, resp, err
	}
	return job, resp, nil
}

// RerunActionRun reruns a completed workflow run (succeeded, failed, cancelled
// or skipped). Rerunning a pending or running run fails with an error.
func (c *Client) RerunActionRun(owner, repo string, runID int64) (*Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, err
	}
	status, resp, err := c.getStatusCode("POST", fmt.Sprintf("/repos/%s/%s/actions/runs/%d/rerun", owner, repo, runID), jsonHeader, nil)
	if err != nil {
		return resp, err
	}
	switch status {
	case http.StatusNoContent, http.StatusOK:
		return resp, nil
	case http.StatusBadRequest:
		return resp, fmt.Errorf("bad request: run may not be completed")
	case http.StatusForbidden:
		return resp, fmt.Errorf("forbidden: permission denied")
	case http.StatusNotFound:
		return resp, fmt.Errorf("repository or run not found")
	default:
		return resp, fmt.Errorf("unexpected Status: %d", status)
	}
}

// RerunActionJob reruns a completed workflow job together with its dependent
// jobs. Rerunning a pending or running job fails with an error.
func (c *Client) RerunActionJob(owner, repo string, jobID int64) (*Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, err
	}
	status, resp, err := c.getStatusCode("POST", fmt.Sprintf("/repos/%s/%s/actions/jobs/%d/rerun", owner, repo, jobID), jsonHeader, nil)
	if err != nil {
		return resp, err
	}
	switch status {
	case http.StatusNoContent, http.StatusOK:
		return resp, nil
	case http.StatusBadRequest:
		return resp, fmt.Errorf("bad request: job may not be completed")
	case http.StatusForbidden:
		return resp, fmt.Errorf("forbidden: permission denied")
	case http.StatusNotFound:
		return resp, fmt.Errorf("repository or job not found")
	default:
		return resp, fmt.Errorf("unexpected Status: %d", status)
	}
}

// GetActionRunLogs downloads a ZIP archive containing the plaintext logs of
// every job in a workflow run. The returned io.ReadCloser streams the raw
// archive bytes and must be closed by the caller.
func (c *Client) GetActionRunLogs(owner, repo string, runID int64) (io.ReadCloser, *Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, nil, err
	}
	return c.getResponseReader(fmt.Sprintf("/repos/%s/%s/actions/runs/%d/logs", owner, repo, runID), jsonHeader)
}

// GetActionJobLogsOption options for downloading an action job's logs.
type GetActionJobLogsOption struct {
	// Attempt selects a specific (1-based) run attempt. When zero (the
	// default) the logs of the latest attempt are returned.
	Attempt int64
}

// GetActionJobLogs downloads the plaintext logs of a single action job. The
// returned io.ReadCloser streams the raw log bytes and must be closed by the
// caller.
func (c *Client) GetActionJobLogs(owner, repo string, jobID int64, opt GetActionJobLogsOption) (io.ReadCloser, *Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, nil, err
	}
	link, _ := url.Parse(fmt.Sprintf("/repos/%s/%s/actions/jobs/%d/logs", owner, repo, jobID))
	if opt.Attempt > 0 {
		q := link.Query()
		q.Set("attempt", strconv.FormatInt(opt.Attempt, 10))
		link.RawQuery = q.Encode()
	}
	return c.getResponseReader(link.String(), jsonHeader)
}
