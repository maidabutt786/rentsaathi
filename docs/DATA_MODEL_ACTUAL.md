# Firestore / Storage model actually used by the website

This file describes the model that the **current React website** reads and writes. The Flutter app
(`mobile/`) and the Cloud Functions must follow this exactly. It is additive to
`docs/data-model.md`: existing field names are contracts and must not be renamed.

## Collections

### `users/{uid}`
| Field | Type | Written by | Notes |
|---|---|---|---|
| `name` | string | client at sign-up | trimmed, 2–50 chars, letters/spaces/.'- only |
| `email` | string | client at sign-up | trimmed, lower-case |
| `phone` | string | client at sign-up | optional, normalised to `+92XXXXXXXXXX` |
| `role` | `student` \| `landlord` \| `admin` | client (student/landlord only) / admin tool | public sign-up can never write `admin` |
| `university` | string | client | student's university name (display string) |
| `verificationStatus` | `pending` \| `approved` \| `rejected` | client (landlord starts `pending`) / admin | |
| `documents` | string[] | landlord | Storage/Cloudinary URLs |
| `suspended` | boolean | admin only | |
| `createdAt` | timestamp | client | |
| `photoURL` | string? | client | optional |
| `savedSearches` | `{id,label,query}[]` | student | |
| `emailVerified` | boolean? | admin/Cloud Function (optional cache) | **Auth** is the source of truth; the app reads `user.emailVerified` from Firebase Auth |

Admin identity: Firebase Auth custom claim `admin: true` **and** `users/{uid}.role == "admin"`.
Both are set by `scripts/create-admin.mjs` and the `setAdminRole` callable.

### `listings/{listingId}`
| Field | Type | Notes |
|---|---|---|
| `ownerId` | string | landlord uid |
| `ownerName` | string | denormalised for public cards |
| `ownerVerificationStatus` | `pending` \| `approved` \| `rejected` | denormalised badge |
| `title`, `description` | string | |
| `price` | number | PKR/month |
| `roomType` | `single` \| `shared` \| `apartment` \| `house` \| `hostel` | |
| `genderRule` | `boys` \| `girls` \| `any` | |
| `areaSqft` | number | |
| `facilities` | string[] | |
| `address`, `city` | string | |
| `location` | `{lat:number,lng:number}` | |
| `distanceToUniversityKm` | number | |
| `universityId` | string | `ug-gujrat`, `pu-lahore`, `qau-islamabad` |
| `images` | string[] | public URLs (Storage or Cloudinary) |
| `status` | `active` \| `paused` \| `removed` | |
| `viewCount`, `enquiryCount` | number | functions/client increments |
| `createdAt`, `updatedAt` | timestamp | |
| `ai` | map \| null | written **only** by Cloud Functions (see below) |
| `aiFairPrice` | `{min,max,flag}` | reserved for Part 3 (do not implement) |
| `reviewStats` | `{count,average,fakeCount}` | reserved for Part 4 |

#### `ai` map (extended additively in Part 2)
```json
{
  "status": "pending | done | error",
  "error": "string|null",
  "fraudScore": 0,
  "fraudLabel": "verified | suspicious | high_risk",
  "duplicateOf": "listingId|null",
  "duplicateSimilarity": 0.0,
  "reasons": ["..."],
  "mode": "bootstrap | trained",
  "modelVersion": "string",
  "analyzedAt": "Timestamp",
  "images": [
    {
      "url": "https://...",
      "label": "genuine | stock_or_reused | unknown",
      "genuineProb": 0.0,
      "stockOrReusedProb": 0.0,
      "duplicateOf": "listingId|null",
      "similarity": 0.0,
      "phashMatch": false,
      "reasons": ["..."]
    }
  ]
}
```
`ai.status` is `pending` while the function runs, `done` after a successful write and `error`
(with `ai.error`) when the AI service is unreachable. A listing is always readable even when `ai`
is missing, `pending` or `error`.

### `imageEmbeddings/{listingId}` (written by Cloud Functions only)
```json
{ "listingId": "...", "vectors": [[...]], "phashes": ["..."], "modelVersion": "...", "updatedAt": "Timestamp" }
```
The AI service rebuilds its in-memory index from this collection at startup when Firebase Admin
credentials are configured.

### `reviews/{reviewId}`
`listingId`, `studentId`, `studentName`, `rating` (1–5), `text`, `createdAt`,
`ai: {authenticityScore, label}` (Part 4 stub — leave `null`).
Part 2 adds a manual moderation path: `reported` (boolean), `reportReason`, `moderationStatus`
(`visible` | `removed`), `moderatedBy`, `moderatedAt`. The AI part stays a stub.

### `chats/{chatId}` and `chats/{chatId}/messages/{messageId}`
Chat: `listingId`, `participants` (2 uids), `names`, `lastMessage`, `updatedAt`.
Message: `senderId`, `text`, `createdAt`, `readBy: string[]`.

### `visitRequests/{id}`
`listingId`, `studentId`, `landlordId`, `preferredDate`, `message`,
`status` (`pending` | `accepted` | `declined` | `completed`), `createdAt`.

### `favorites/{favoriteId}`
`studentId`, `listingId`, `createdAt`.

### `flaggedQueue/{id}` (`flag_<listingId>`)
`listingId`, `ownerId`, `fraudScore`, `fraudLabel`, `reasons`, `duplicateOf`, `duplicateSimilarity`,
`images`, `title`, `city`, `status` (`open` | `approved` | `actioned`), `createdAt`, `updatedAt`,
`reviewedBy`, `reviewedAt`. Part 2 adds `aiImages` (per-photo results) additively.

### `universities/{id}`
`name`, `city`, `lat`, `lng`.

## Storage layout
```
listings/{ownerUid}/{listingId}/{filename}   public read, owner write (max 8 MB, image/*)
verification/{uid}/{filename}                owner + admin read
avatars/{uid}/{filename}                     public read
```
The website currently uploads draft photos to `listings/{uid}/drafts/{timestamp}-{index}-{name}`.
The path segment `{listingId}` is therefore `drafts` before the listing exists. Cloud Functions
never write Storage.

## Reserved for later parts (do not implement in Part 2)
* `listings.aiFairPrice` — fair price (Part 3).
* `listings.reviewStats`, `reviews.ai` — fake-review NLP (Part 4).
* `listings.recommendationTags` — recommender (Part 4).
