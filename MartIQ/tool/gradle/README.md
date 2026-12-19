# Gradle dependency verification

`verification-metadata.xml` in this folder lists the sha256 of every artifact the
Android build resolves. The build copies it to `android/gradle/` after
`flutter create` and runs with `org.gradle.dependency.verification=strict`, so an
artifact whose checksum is not in the file fails the build instead of being used.

AGP and Kotlin are pinned in the workflow step "Pin AGP and Kotlin, enable
dependency verification": 9.3.1 and 2.4.20.

## When the build turns red

A Flutter or AGP bump changes the resolved artifacts, so strict verification
fails until the metadata is regenerated. That is expected, not a bug.

Regenerate it:

1. Actions -> "Gradle verification metadata" -> Run workflow (main).
2. Download the `gradle-verification-metadata` artifact when the run finishes.
3. Replace `tool/gradle/verification-metadata.xml` with the downloaded file and
   commit it with the version bump that caused the change.
4. Read the diff before committing: every added `<component>` is a new artifact
   you are now trusting. If one of them is unexpected, stop and find out why
   before it goes in.

Do not disable strict mode to get a build through. If a checksum genuinely
changed for an artifact you already trust, that is the thing worth looking at.
