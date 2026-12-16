: \ SOURCE >IN ! DROP ; IMMEDIATE
\ Prelude for the Hayes test files: CORE EXT words they use that
\ CamelForth/80 v1.2 does not define.
0 CONSTANT FALSE  -1 CONSTANT TRUE
: .( [CHAR] ) WORD COUNT TYPE ; IMMEDIATE
