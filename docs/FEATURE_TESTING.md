# Feature Testing

Every UC branch includes a `spec/features/<use_case>_spec.rb` as part of its definition of done.

**Why**: This is the automated proof that the architecture's core claim holds — every CLI usage example in `docs/DOMAIN_DESIGN.md` is reachable purely through public Interactors with no access to internals.

**Principles**:
- Cover every CLI example and named error in the UC's `DOMAIN_DESIGN.md` section
- Public interactors only — `grep -r "internals" spec/features/` must return zero matches
- Assert return-value content, not just success/failure status
- Each scenario carries a leading comment with the literal CLI command it represents
- Only `AiClient#complete` is stubbed; everything else runs for real

See `spec/features/support/feature_helper.rb` and existing specs for helpers and examples.
