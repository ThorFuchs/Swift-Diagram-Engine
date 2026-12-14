# Security policy

Security fixes target the latest release. Older releases do not receive
backports.

Please report suspected vulnerabilities privately through [GitHub's private
vulnerability reporting](https://github.com/ThorFuchs/Swift-Diagrams/security/advisories/new).
Do not include exploit details in a public issue. Include the package and OS
versions, the affected API, the diagram language, and a minimal input and
reproduction. If private reporting is unavailable, use GitHub's private contact
or report-abuse tools rather than publishing sensitive details.

Swift-Diagrams passes sources to the engine packages and adds no rendering of
its own. Each engine documents its safeguards and limits in its own security
guide; if a problem lies in an engine, it may be fixed there first.
