# Mobile API contract — Profile & User Management

The Flutter app's Profile screen (`lib/screens/profile_screen.dart`) is built
against the endpoints below. **None of them exist in the Laravel API yet** —
`routes/api.php` currently stops at `/login`, `/logout`, `/user`, and the
CRUD resources. This document is the spec for adding them.

The web app already has the equivalent logic in
`app/Http/Controllers/ProfileController.php` and
`app/Http/Controllers/UserManagementController.php` (session-auth, Blade). The
work is to expose the same behaviour as JSON under `auth:sanctum`.

Base URL: same as the rest of the API (`.../public/api`).
All requests send `Authorization: Bearer <token>`, `Accept: application/json`.

Normalized user shape used by every response here:

```json
{
  "id": 7,
  "name": "Aisyah",
  "email": "aisyah@example.com",
  "role": "Staff",          // Admin | Staff | Guest
  "status": "Active",       // Active | Inactive
  "last_login": "2026-08-20T09:15:00.000000Z"  // nullable
}
```

---

## Profile (any authenticated user)

### `GET /api/profile`
Returns the current user.

```json
{ "data": { ...normalized user... } }
```

If this route is absent the client silently falls back to `GET /api/user`
(the raw Eloquent model), so shipping the rest without this one still works —
but adding it keeps the shape consistent.

### `PUT /api/profile`
Body:
```json
{ "User_Name": "Aisyah", "User_Email": "aisyah@example.com" }
```
Validation mirrors `ProfileController::update` — both required, `User_Name`
max 40 and unique (ignoring self), `User_Email` a valid email and unique
(ignoring self).

Success:
```json
{ "success": true, "data": { ...normalized user... }, "message": "Profile updated." }
```
Validation failure: `422` with the standard Laravel `{ message, errors }` bag.

### `PUT /api/profile/password`
Body:
```json
{
  "current_password": "...",
  "new_password": "...",
  "new_password_confirmation": "..."
}
```
Rules from `ProfileController::updatePassword`: `current_password` required and
must match the stored hash; `new_password` min 8 and `confirmed`. A wrong
current password returns `422` with
`errors: { "current_password": ["..."] }`.

Success:
```json
{ "success": true, "message": "Password changed." }
```

---

## User Management (Admin only)

Every route below must reject a non-Admin token with `403`. The client also
hides the "Manage Users" tab unless `role == "Admin"`, but the server check is
the real gate. Suggested guard: a middleware or a
`abort_unless($request->user()->User_Role === 'Admin', 403)` at the top of
each action.

### `GET /api/users?page=N`
Paginated, 15 per page (matches the web `->paginate(15)`).

```json
{
  "data": [ { ...normalized user... }, ... ],
  "meta": { "current_page": 1, "last_page": 3, "total": 42 }
}
```
(`links` may be included; the client only reads `meta`.)

### `POST /api/users`
Body:
```json
{
  "User_Name": "New Person",
  "User_Email": "new@example.com",
  "User_Password": "at-least-8",
  "User_Role": "Staff",
  "Status": "Active"
}
```
Validation from `UserManagementController::store` — name max 40 + unique,
email valid + unique, password min 8, role in `[Admin,Staff,Guest]`, status in
`[Active,Inactive]`.

Success: `{ "success": true, "data": { ...normalized user... }, "message": "User created." }`

### `PUT /api/users/{id}`
Body — `User_Password` optional (omit / blank = keep current):
```json
{
  "User_Name": "...",
  "User_Email": "...",
  "User_Role": "Staff",
  "Status": "Active",
  "User_Password": "optional-new-8+"
}
```
Guard rail from the web controller: an admin editing **their own** row cannot
set `User_Role` to anything other than `Admin` → `422`
`errors: { "User_Role": ["You cannot remove your own Admin role."] }`.
(The client pre-checks this too, but keep the server rule.)

Success: `{ "success": true, "data": { ...normalized user... }, "message": "User updated." }`

### `DELETE /api/users/{id}`
Guard rails from `UserManagementController::destroy`:
- cannot delete your own account → `422`/`403` with a message
- cannot delete the last remaining Admin → `422`/`403` with a message

Success: `{ "success": true, "message": "User deleted." }`

---

## Suggested `routes/api.php` additions

```php
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/profile', [Api\ProfileController::class, 'show']);
    Route::put('/profile', [Api\ProfileController::class, 'update']);
    Route::put('/profile/password', [Api\ProfileController::class, 'updatePassword']);

    // Admin-gated inside the controller (or via a can:manage-users middleware)
    Route::apiResource('users', Api\UserManagementController::class)
        ->only(['index', 'store', 'update', 'destroy']);
});
```

Until these ship, the Profile screen still renders: the identity card and the
"My Work" lists (assigned leads + pending activities) are derived client-side
from `/api/leads` and `/api/activities`. Only Save / Update Password / the
Manage Users tab will show an error banner.

---

# Attachments

The web CRM's `AttachmentController` is session-auth and returns
`back()->with(...)`. The mobile app needs a JSON/multipart equivalent —
`Api\AttachmentController` — reusing the **same** `Attachment` model,
`Attachment::FOLDER_MAP`, allowed-extension list, and the **dual-disk write**
(`Storage::disk('network')` for the VPS copy + `Storage::disk('google')` for
the Google Drive backup, tracking `Is_On_Local` / `Is_On_Drive`). The mobile
client never talks to Drive directly — it uploads once and the server mirrors.

`entity_type` is one of `Company | Contacts | Leads | Activity | Notes`
(the mobile app only sends the first four).

Normalized attachment shape:

```json
{
  "id": 12,
  "entity_type": "Company",
  "entity_id": 7,
  "original_name": "quote.pdf",
  "stored_name": "quote.pdf",
  "file_type": "application/pdf",
  "file_size": 84213,
  "uploaded_by": 1,
  "is_on_local": true,
  "is_on_drive": true,
  "created_at": "2026-08-27T09:15:00.000000Z"
}
```

### `GET /api/attachments?entity_type=Company&entity_id=7`
```json
{ "data": [ { ...attachment... }, ... ] }
```

### `POST /api/attachments`  (multipart/form-data)
Fields: `Entity_Type`, `Entity_ID`, and one or more `file[]`. Same validation
as the web controller (`file.*` → `file`, `max:10240` KB; extension in
`jpg,jpeg,png,gif,pdf,doc,docx,xls,xlsx,txt`). Server writes each file to the
`network` disk **and** the `google` disk, then creates the row.

```json
{
  "success": true,
  "data": [ { ...created attachment... } ],
  "message": "1 file(s) uploaded.",
  "rejected": [],           // unsupported type
  "partial": [],            // landed on only one of the two disks
  "failed": []              // landed nowhere
}
```

### `GET /api/attachments/{id}/download`
Streams the raw bytes with `Content-Disposition: attachment; filename="…"` and
the stored `Content-Type`. Serve from `network`, fall back to `google`. `404`
if the file is gone from both. The mobile client sends the bearer token and
saves the response to a temp file, so a plain browser URL is not enough — this
must accept `Authorization: Bearer`.

### `DELETE /api/attachments/{id}?delete_backup=0|1`
`delete_backup=1` also removes the Google Drive copy; otherwise only the local
copy goes and the backup is kept (mirrors the web `destroy`).

```json
{ "success": true, "message": "Attachment deleted. Backup kept in Google Drive." }
```

### Suggested `routes/api.php`

```php
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/attachments', [Api\AttachmentController::class, 'index']);
    Route::post('/attachments', [Api\AttachmentController::class, 'store']);
    Route::get('/attachments/{id}/download', [Api\AttachmentController::class, 'download']);
    Route::delete('/attachments/{id}', [Api\AttachmentController::class, 'destroy']);
});
```

Until this ships, the Attachments block on each detail screen shows an error
line instead of a list, and Upload reports the failure.
