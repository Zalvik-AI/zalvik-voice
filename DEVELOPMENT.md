# Reproducible source verification

Run `bash ci/verify.sh` with Node 26.13.0 / npm 11.20.0. Use committed lockfiles (`npm ci`), never `npm install` to reproduce a release. Guard/Voice/OS also use Python 3.12.12; OS uses Go 1.24.0. Run `bash ci/dependencies.sh` for high/critical production dependency advisories. Development dependency findings still require review before packaging; this gate does not certify every dependency safe.

Copy the applicable `.env.example` to an ignored local environment file. Leave credentials blank unless an authorized owner supplies development-only values. Never copy production environment exports into source, Actions, PRs or logs. CI uses no repository secrets, cloud credentials, databases, payment services or model downloads. Labyrinth build placeholders only test compilation, not authentication.

The pinned source-verification workflow uses one standard Linux runner, read-only token, 25-minute timeout, cancellation of superseded runs, no artifacts or caches, no schedules and no deployment permissions. It runs on PRs or explicit dispatch. Before enabling, verify the organization Actions budget remains 0 with stop-usage enabled. On 2026-12-12 the organization Free plan included $12/month of compute; private compute shares this allowance with other included services. Public standard runners are free. Exhaustion must stop jobs, never increase spending. See https://docs.github.com/en/billing/concepts/product-billing/github-actions .

Gitleaks 8.30.1 scans only the sanitized checkout, not preserved historical bundles. Downloads are SHA-256 checked; scanner output is fully redacted. Existing exact-fingerprint exceptions are reviewed public identifiers and synthetic fixtures, not a blanket exemption. Do not upload local archives or runtime data.

Passing source CI is not deployment authorization, database integration proof, native installer verification, a license grant, or model quality validation. Preserve existing production configuration and private visibility.

Legacy packaging, artifact-upload and scheduled workflows were disabled through repository workflow controls on 2026-12-12; files are retained. Only the no-upload source verification workflow is intended to run. Native releases remain manual, separately authorized operations.
