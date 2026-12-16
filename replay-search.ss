;; No lab definitions in this process.
(import (chezscheme))
(load "out/search.scm")
(assert (contains-aaab? "aaaaaab"))
(assert (not (contains-aaab? "aaaaaa")))
(display "Generated matcher passed in fresh Chez.\n")
