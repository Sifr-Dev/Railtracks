# Changelog

## [Unreleased]

### Added

- Initial `railtracks` gem skeleton: Rails engine, opt-in track configuration,
  install generator, and the pure retention domain objects (`Registry`,
  `RetentionPeriod`, `SchemaAudit`, `SchemaFingerprint`, `SubjectToken`).
- The retention track is being extracted from the demonstration application.
  The receipt model, execution services and migrations are not part of the gem
  yet.
