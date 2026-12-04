// Copyright 2024 The Forgejo Authors. All rights reserved.
// Use of this source code is governed by a MIT-style
// license that can be found in the LICENSE file.

package forgejo

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"

	"github.com/denkhaus/forgejo-sdk/forgejo/v2/models"
)

// LockIssue locks the conversation of an issue. An optional reason can be
// supplied via opt; an empty IssueLockOption locks without a reason.
func (c *Client) LockIssue(owner, repo string, index int64, opt models.IssueLockOption) (*Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, err
	}
	body, err := json.Marshal(&opt)
	if err != nil {
		return nil, err
	}
	status, resp, err := c.getStatusCode("PUT", fmt.Sprintf("/repos/%s/%s/issues/%d/lock", owner, repo, index), jsonHeader, bytes.NewReader(body))
	if err != nil {
		return resp, err
	}
	switch status {
	case http.StatusNoContent, http.StatusOK:
		return resp, nil
	case http.StatusForbidden:
		return resp, fmt.Errorf("forbidden: permission denied")
	case http.StatusNotFound:
		return resp, fmt.Errorf("issue not found")
	case http.StatusConflict:
		return resp, fmt.Errorf("conflict: issue is already locked")
	case http.StatusUnprocessableEntity:
		return resp, fmt.Errorf("invalid or missing lock reason")
	default:
		return resp, fmt.Errorf("unexpected Status: %d", status)
	}
}

// UnlockIssue unlocks the conversation of a previously locked issue.
func (c *Client) UnlockIssue(owner, repo string, index int64) (*Response, error) {
	if err := escapeValidatePathSegments(&owner, &repo); err != nil {
		return nil, err
	}
	status, resp, err := c.getStatusCode("DELETE", fmt.Sprintf("/repos/%s/%s/issues/%d/lock", owner, repo, index), jsonHeader, nil)
	if err != nil {
		return resp, err
	}
	switch status {
	case http.StatusNoContent, http.StatusOK:
		return resp, nil
	case http.StatusForbidden:
		return resp, fmt.Errorf("forbidden: permission denied")
	case http.StatusNotFound:
		return resp, fmt.Errorf("issue not found")
	default:
		return resp, fmt.Errorf("unexpected Status: %d", status)
	}
}
