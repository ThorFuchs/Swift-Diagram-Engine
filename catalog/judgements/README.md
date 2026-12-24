# Judgements

`judgements.tsv` has one row per condition of a contract that no program can
check, such as whether the parts of a total are disjoint:

| Column | Meaning |
| --- | --- |
| `specimen` | the specimen whose data the condition is about |
| `statement` | a sentence that the person who has the data can confirm |

Everything else in the `constraints` of its contract is a rule in
`SemanticRules`. The table stays beside those rules, because it says what they
leave open. A specimen without rows here has rules too; its conditions haven't
been sorted into the two kinds yet.
