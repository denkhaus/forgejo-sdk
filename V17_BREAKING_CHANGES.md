# Forgejo SDK v2.7.0 (Forgejo 17.0.2) Breaking Changes

Breaking changes for consumers upgrading from `forgejo/v2.6.x-forgejo-16.x` to
`forgejo/v2.7.0-forgejo-17.0.2`. All changes are fallout of regenerating the
models from the Forgejo 17.0.2 swagger definition (`swagger.v1.json`,
`17.0.2+gitea-1.22.0`).

## 1. `EditDeadlineOption.Deadline` is now a value

```go
// before (v2.6.x)
Deadline *strfmt.DateTime `json:"due_date,omitempty"`

// after (v2.7.0)
Deadline strfmt.DateTime `json:"due_date,omitempty"`
```

**Consumer impact:** assignments that took `&deadline` (pointer) no longer
compile — pass the value directly. `nil` is no longer representable; omit the
deadline via the zero value (`strfmt.DateTime{}`), which the `Validate()`
implementation treats as "not required".

## 2. `IssueMeta` fields are now pointers

```go
// after (v2.7.0)
Index *int64  `json:"index"`
Name  *string `json:"repo"`   // was: Name string
Owner *string `json:"owner"`  // was: Owner string
```

**Consumer impact:** direct construction of `models.IssueMeta` (e.g. for
`CreatePullRequestOption.Head` / `Base`) must take addresses
(`&owner, &repoName, &index`). Reads must nil-check before deref. The fields
remain `required` in the swagger schema, so `Validate()` still rejects unset
values.

## 3. `Release.ArchiveDownloadCount` is now a typed pointer

```go
// after (v2.7.0)
ArchiveDownloadCount *TagArchiveDownloadCount `json:"archive_download_count,omitempty"`
```

**Consumer impact:** the field was previously an inline struct value; it is now
a pointer to the new `TagArchiveDownloadCount` model. Nil-check before reading
per-format counts — older servers may omit the field entirely (`omitempty`).

---

*Upgrade: Forgejo 16.0.2 → 17.0.2, swagger `17.0.2+gitea-1.22.0`, models
regenerated with go-swagger@latest (200 files).*
