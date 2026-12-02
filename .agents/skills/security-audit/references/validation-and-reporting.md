# Validation and reporting

## Independent validation

The checker did not discover the candidate. Give the checker the source reference, candidate contract, trace, evidence locators, and relevant contrary controls. Do not give it the finder's conclusion as an instruction.

Try to falsify in this order:

1. the lower-trust principal cannot reach the entry;
2. canonicalization changes the claimed input;
3. authentication, authorization, tenant, or state policy blocks the path;
4. propagation does not reach the sink;
5. the sink is not sensitive in the claimed context;
6. required conditions are impossible or materially narrower;
7. the observed result came from the fixture, mock, or environment rather than the product.

The validator may reduce scope, impact, likelihood, severity, or confidence. It may reject the candidate. It does not raise severity beyond demonstrated impact.

## When the independent checker cannot complete the review

The run owner must attempt the checks above in order for every finding marked `needs_validation` before writing `findings.json`. If a finding claims that the lower-trust principal can reach a named entry point, use the trigger, route, or access-control configuration that governs entry to assess that claim. Update the verdict if the evidence supports a different one.

For each finding that remains `needs_validation`, record what prevented validation in `blockers`. In `validation_plan`, list the completed checks or state that you could not complete any. List the checks that remain.

Mark the run `incomplete`. In `incomplete_reason`, state why the reserved independent review did not complete and include the assigned checker's ID if available.

## Report

Lead with run status and scope. Then report confirmed findings in descending severity, impact, confidence, and fix cost. Replicated confirmed findings lead; theoretical suggestions are secondary. Keep findings needing validation separate from confirmed work. Still output `needs_validation` records whose potential impact is high or critical, with blockers and an exact validation plan. Low-interest theories may be summarized or omitted. Summarize rejected candidates only when retaining them avoids repeated work.

Every confirmed finding includes the finding contract, evidence kind, observed minimum result, affected versions or configurations when known, and smallest fix. Name a regression guard when already known; otherwise defer it. A regression guard is a remediation hint for a later fix request, not a precondition for including the finding in the report. State unreviewed and blocked areas explicitly.

Do not claim absence of vulnerabilities. Say which attack classes and paths were covered at the recorded source reference. A complete run means its ledger is internally accounted for, not that the product is secure.

When the person separately requests a fix, the deferred or named regression guard becomes the executable check that must fail for the claimed cause before product code changes, per working-rules and `engineering-audit` remediation. Prefer policy-refusal or minimum observable asserts. If replication fails or is blocked, do not fix.

Run the artifact validator after writing the report. Record the exact command and result. Review the final prose for claims that outrun evidence, accidental secrets, private locators, exploit detail that exceeds the audience's need, and fixes that move the control away from the last trusted decision.
