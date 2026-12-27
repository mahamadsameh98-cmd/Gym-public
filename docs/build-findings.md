# What the build does to the app before it becomes an APK

The CI workflow is not a plain build. It changes the checkout on the runner, and
everything it changes is invisible to anyone reading the repository. An APK is
therefore not built from what we read here, and the differences matter.

## The one with a user-visible consequence

`.github/workflows/build.yml` patches `android/app/build.gradle.kts` to exclude
`com.google.mlkit:text-recognition` and add
`com.google.android.gms:play-services-mlkit-text-recognition`.

That is the unbundled recogniser: the model is not in the APK, it is fetched
through Google Play Services on first use. So on a phone without Play Services,
or offline the first time the camera screen is opened, the reader has no model
and the InBody read cannot work at all.

The trade is real and it is his to make:

- Bundled (`com.google.mlkit:text-recognition`): about 4 MB per architecture
  added to the APK, works offline with no Play Services, model available
  immediately.
- Unbundled (what we ship): about 260 KB, and the first read needs Play Services
  and a network.

Until it is decided, nothing in the app may promise offline reading in a
sentence the user reads.

## The rest of what the workflow changes

- Rewrites the signing config to `release` and decodes the project's keystore
  into the checkout, removing it again after the last build step.
- Turns off release lint, because AGP's `lintVital` crashes inside a dependency.
- Edits `AndroidManifest.xml` alongside the dependency patch.
- Reads the version from `pubspec.yaml` and names the artifact with it, so an
  artifact name and the version in the app cannot drift.

Each of those belongs in the repository eventually. Tonight they stay where they
are: a working, signed build beats an untested change to the pipeline.
