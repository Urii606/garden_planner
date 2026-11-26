# Supabase photo storage with Firebase Auth

This optional backend stores plant images in a private Supabase bucket while
Firebase continues to handle sign-in and Firestore metadata. Firebase Storage
remains the default when both Supabase defines are absent. No Firebase billing,
plan, bucket or other resources are changed by these files.

## Configure authentication and storage

1. In Supabase Authentication settings, add a Firebase third-party integration
   for the exact Firebase project ID used by this app.
2. Use a trusted Firebase Admin environment to assign the custom claim
   `role: authenticated` to each participating user, preserving existing claims.
   Existing ID tokens must be refreshed after the claim changes. For a small
   project without deployed functions, administer each existing/new account
   manually; the client cannot grant this role to itself. See the
   [official Firebase integration guide](https://supabase.com/docs/guides/auth/third-party/firebase-auth).
3. Replace `YOUR_FIREBASE_PROJECT_ID` in [storage.sql](./storage.sql), then run it
   in the Supabase SQL editor. It creates the private `plant-photos` bucket,
   limits images to 5 MiB, and restricts access to the verified Firebase token's
   text `sub` under `users/{uid}/plants/{plantId}/{filename}`. It also checks the
   issuer and audience. The restrictive policy prevents broader permissive
   policies from granting access to another owner's images. See
   [Storage access control](https://supabase.com/docs/guides/storage/security/access-control).

For manual claim assignment, run this snippet only in an existing, trusted
Node.js Admin environment with Application Default Credentials and the
`firebase-admin` package. Keep Admin credentials out of Flutter and Git:

```javascript
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
initializeApp({ credential: applicationDefault() });
const auth = getAuth();
const user = await auth.getUser('vdlPrVXEfJOS7cCFUto91w74Zd43');
await auth.setCustomUserClaims(user.uid, {
  ...user.customClaims,
  role: 'authenticated',
});
```

Afterward sign out and back in, or refresh with
`await FirebaseAuth.instance.currentUser?.getIdToken(true)`.

## Select the backend

```powershell
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_OR_PUBLISHABLE_KEY
```

Only the public anon/publishable key belongs in this build configuration.
Secret/service-role keys are rejected by the repository. Every Storage REST
request sends a Firebase ID token in `Authorization: Bearer` and the public key
in `apikey`. No Supabase password session or token exchange is used.

[SupabasePhotoRepository](../../lib/core/repositories/supabase_photo_repository.dart)
implements the existing upload/remove contract and can also be injected directly
into `PlantPhotoEditor`. It returns paths prefixed with
`supabase:plant-photos/` so cleanup cannot target an object in the wrong provider.
The actual Storage object path excludes this marker. HTTP upload progress
reports start and completion; it does not estimate network transfer progress.

## Keep saved photos viewable

Signed URLs last one hour. The durable reference is `photoPath`; the saved
`photoUrl` is a temporary display URL. Use
[PlantPhoto](../../lib/core/widgets/plant_photo.dart) for both detail and list
images. It signs a new URL from the path when mounted, renews it halfway through
its lifetime, and allows retry after image load failure. It uses the existing
GardenState provider to ensure an owner is signed in.

Signed URLs grant read access to their holder until expiry; do not log or share
them as permanent links. This follows Supabase's
[private download model](https://supabase.com/docs/guides/storage/serving/downloads).

Changing providers does not migrate existing photos. Existing Firebase URLs
remain displayable; replacing a photo from another backend preserves the old
object and shows a cleanup warning. Remove such old objects manually from their
original backend after confirming the new metadata saved successfully.

## Verify the configured project

With two Firebase accounts, confirm that each can upload, sign and delete only
its own objects. Anonymous requests and cross-owner signing/deletion must fail.
Test wrong issuer/audience, a missing authenticated claim, an image over 5 MiB,
and a disallowed MIME type. These require the configured Supabase project;
local HTTP tests validate request/cleanup behavior without contacting it.
