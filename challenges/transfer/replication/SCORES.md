# Replication with a second seed

Each input links to the exact Scheme source. A win requires an old compiler miss, 46 correct comparisons, a checked certificate, cheaper execution at ten items and growth within 2.3× on every doubling in both sweeps.

| Group | Programs | New wins | Old plans | Cheaper at 8 | Median work ratio at 10 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Development | 20 | 20 | 0 | 20 | 13.02× |
| Extrema | 20 | 20 | 0 | 20 | 45.24× |
| Totals | 20 | 20 | 0 | 20 | 5.71× |
| Combined | 20 | 20 | 0 | 20 | 12.99× |
| Stretch | 20 | 2 | 0 | 2 | 1.00× |
| Holdout | 80 | 62 | 0 | 62 | 8.72× |

The median above includes declines at 1×, representing execution of the original. Among wins alone the median was 12.99×.

One local timing sample on the wins, in microseconds. Median discovery and emission took 176, median original execution took 6701, and median generated execution took 656. Adding setup to execution was cheaper in 62 of 62 wins. These timings are diagnostic and excluded from scoring.

## Holdout

| Source | Group | Result | Slots | Original 8 | New 8 | Original 10 | New 10 | Ratio |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [01](test.scm#L2) | extrema | win | 2 | 43411 | 2370 | 173971 | 2938 | 59.21× |
| [02](test.scm#L3) | extrema | win | 6 | 64171 | 10671 | 258475 | 13311 | 19.42× |
| [03](test.scm#L4) | extrema | win | 4 | 53596 | 4225 | 214876 | 5249 | 40.94× |
| [04](test.scm#L5) | extrema | win | 6 | 66356 | 7373 | 266036 | 9173 | 29.00× |
| [05](test.scm#L6) | extrema | win | 6 | 56166 | 5418 | 225126 | 6726 | 33.47× |
| [06](test.scm#L7) | extrema | win | 1 | 35751 | 1263 | 143271 | 1563 | 91.66× |
| [07](test.scm#L8) | extrema | win | 2 | 51051 | 2997 | 204651 | 3725 | 54.94× |
| [08](test.scm#L9) | extrema | win | 2 | 43411 | 2530 | 173971 | 3138 | 55.44× |
| [09](test.scm#L10) | extrema | win | 2 | 45941 | 2517 | 184181 | 3125 | 58.94× |
| [10](test.scm#L11) | extrema | win | 2 | 48586 | 4237 | 186570 | 5185 | 35.98× |
| [11](test.scm#L12) | extrema | win | 6 | 54361 | 10253 | 217945 | 12773 | 17.06× |
| [12](test.scm#L13) | extrema | win | 6 | 61256 | 5085 | 245576 | 6313 | 38.90× |
| [13](test.scm#L14) | extrema | win | 4 | 43401 | 4238 | 173961 | 5262 | 33.06× |
| [14](test.scm#L15) | extrema | win | 2 | 53596 | 2517 | 214876 | 3125 | 68.76× |
| [15](test.scm#L16) | extrema | win | 1 | 51051 | 1903 | 204651 | 2363 | 86.61× |
| [16](test.scm#L17) | extrema | win | 6 | 53606 | 6045 | 214886 | 7513 | 28.60× |
| [17](test.scm#L18) | extrema | win | 2 | 56156 | 2677 | 225116 | 3325 | 67.70× |
| [18](test.scm#L19) | extrema | win | 2 | 66366 | 2917 | 266046 | 3625 | 73.39× |
| [19](test.scm#L20) | extrema | win | 2 | 48501 | 3157 | 194421 | 3925 | 49.53× |
| [20](test.scm#L21) | extrema | win | 4 | 51041 | 4865 | 204641 | 6049 | 33.83× |
| [21](test.scm#L22) | totals | win | 20 | 75469 | 54579 | 302541 | 68161 | 4.44× |
| [22](test.scm#L23) | totals | win | 12 | 59399 | 18875 | 238087 | 23515 | 10.12× |
| [23](test.scm#L24) | totals | win | 12 | 60749 | 22767 | 248653 | 28435 | 8.74× |
| [24](test.scm#L25) | totals | win | 12 | 67899 | 25767 | 266363 | 32165 | 8.28× |
| [25](test.scm#L26) | totals | win | 30 | 82452 | 73199 | 336212 | 91891 | 3.66× |
| [26](test.scm#L27) | totals | win | 18 | 62749 | 29873 | 251341 | 37217 | 6.75× |
| [27](test.scm#L28) | totals | win | 18 | 63688 | 38367 | 278152 | 48007 | 5.79× |
| [28](test.scm#L29) | totals | win | 30 | 81961 | 67439 | 333993 | 84311 | 3.96× |
| [29](test.scm#L30) | totals | win | 18 | 65414 | 32255 | 261642 | 40167 | 6.51× |
| [30](test.scm#L31) | totals | win | 20 | 77049 | 43359 | 302945 | 53931 | 5.62× |
| [31](test.scm#L32) | totals | win | 20 | 65364 | 30759 | 261972 | 38311 | 6.84× |
| [32](test.scm#L33) | totals | win | 20 | 73499 | 49499 | 299291 | 61951 | 4.83× |
| [33](test.scm#L34) | totals | win | 18 | 68887 | 33505 | 272663 | 41577 | 6.56× |
| [34](test.scm#L35) | totals | win | 30 | 84744 | 69349 | 339720 | 86501 | 3.93× |
| [35](test.scm#L36) | totals | win | 30 | 79389 | 56709 | 318237 | 70681 | 4.50× |
| [36](test.scm#L37) | totals | win | 20 | 80918 | 47279 | 324758 | 58551 | 5.55× |
| [37](test.scm#L38) | totals | win | 12 | 54299 | 17235 | 217627 | 21455 | 10.14× |
| [38](test.scm#L39) | totals | win | 20 | 82024 | 47699 | 328808 | 59491 | 5.53× |
| [39](test.scm#L40) | totals | win | 12 | 61109 | 20035 | 244917 | 24955 | 9.81× |
| [40](test.scm#L41) | totals | win | 30 | 83619 | 66489 | 335267 | 82921 | 4.04× |
| [41](test.scm#L42) | combined | win | 12 | 58559 | 9105 | 234687 | 11297 | 20.77× |
| [42](test.scm#L43) | combined | win | 18 | 58228 | 20827 | 233332 | 26203 | 8.90× |
| [43](test.scm#L44) | combined | win | 24 | 56745 | 19037 | 228297 | 24729 | 9.23× |
| [44](test.scm#L45) | combined | win | 4 | 55619 | 4713 | 222659 | 5925 | 37.58× |
| [45](test.scm#L46) | combined | win | 4 | 59069 | 5870 | 236733 | 7322 | 32.33× |
| [46](test.scm#L47) | combined | win | 18 | 58260 | 21843 | 233513 | 27535 | 8.48× |
| [47](test.scm#L48) | combined | win | 8 | 55159 | 8768 | 221047 | 10984 | 20.12× |
| [48](test.scm#L49) | combined | win | 18 | 60956 | 22701 | 245788 | 29025 | 8.47× |
| [49](test.scm#L50) | combined | win | 8 | 57914 | 12920 | 225146 | 16220 | 13.88× |
| [50](test.scm#L51) | combined | win | 12 | 62629 | 15532 | 251045 | 19492 | 12.88× |
| [51](test.scm#L52) | combined | win | 8 | 55999 | 7469 | 224447 | 9405 | 23.86× |
| [52](test.scm#L53) | combined | win | 18 | 54188 | 19898 | 217356 | 24994 | 8.70× |
| [53](test.scm#L54) | combined | win | 4 | 52599 | 3572 | 210807 | 4476 | 47.10× |
| [54](test.scm#L55) | combined | win | 24 | 61259 | 21845 | 245579 | 27589 | 8.90× |
| [55](test.scm#L56) | combined | win | 8 | 58044 | 13603 | 233916 | 17067 | 13.71× |
| [56](test.scm#L57) | combined | win | 12 | 58124 | 14117 | 232972 | 17781 | 13.10× |
| [57](test.scm#L58) | combined | win | 18 | 59540 | 25277 | 246864 | 31841 | 7.75× |
| [58](test.scm#L59) | combined | win | 24 | 55130 | 25798 | 220935 | 32582 | 6.78× |
| [59](test.scm#L60) | combined | win | 18 | 63144 | 25338 | 252676 | 32226 | 7.84× |
| [60](test.scm#L61) | combined | win | 9 | 59809 | 9415 | 238945 | 12095 | 19.76× |
| [61](test.scm#L62) | stretch | declined · item-dependent direction | – | 61451 | – | 255755 | – | – |
| [62](test.scm#L63) | stretch | declined · item-dependent direction | – | 70687 | – | 285087 | – | – |
| [63](test.scm#L64) | stretch | declined · item-dependent direction | – | 56156 | – | 225116 | – | – |
| [64](test.scm#L65) | stretch | declined · item-dependent direction | – | 71566 | – | 288158 | – | – |
| [65](test.scm#L66) | stretch | declined · item-dependent direction | – | 65024 | – | 260608 | – | – |
| [66](test.scm#L67) | stretch | declined · item-dependent direction | – | 76522 | – | 303022 | – | – |
| [67](test.scm#L68) | stretch | declined · item-dependent direction | – | 56156 | – | 225116 | – | – |
| [68](test.scm#L69) | stretch | declined · item-dependent direction | – | 63816 | – | 255816 | – | – |
| [69](test.scm#L70) | stretch | declined · item-dependent direction | – | 68764 | – | 275612 | – | – |
| [70](test.scm#L71) | stretch | declined · open family of path observations | – | 66319 | – | 265315 | – | – |
| [71](test.scm#L72) | stretch | declined · item-dependent direction | – | 76819 | – | 307987 | – | – |
| [72](test.scm#L73) | stretch | declined · item-dependent direction | – | 78084 | – | 313073 | – | – |
| [73](test.scm#L74) | stretch | declined · open family of path observations | – | 70304 | – | 281248 | – | – |
| [74](test.scm#L75) | stretch | win | 6 | 54361 | 9389 | 217945 | 11693 | 18.64× |
| [75](test.scm#L76) | stretch | declined · open family of path observations | – | 65221 | – | 262085 | – | – |
| [76](test.scm#L77) | stretch | declined · open family of path observations | – | 56926 | – | 228190 | – | – |
| [77](test.scm#L78) | stretch | declined · item-dependent direction | – | 60594 | – | 242866 | – | – |
| [78](test.scm#L79) | stretch | declined · item-dependent direction | – | 67861 | – | 278885 | – | – |
| [79](test.scm#L80) | stretch | win | 12 | 49148 | 13543 | 196988 | 16995 | 11.59× |
| [80](test.scm#L81) | stretch | declined · item-dependent direction | – | 72419 | – | 290275 | – | – |

## Development

| Source | Group | Result | Slots | Original 8 | New 8 | Original 10 | New 10 | Ratio |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [01](../first/train.scm#L2) | extrema | win | 2 | 43391 | 2197 | 173951 | 2725 | 63.84× |
| [02](../first/train.scm#L3) | extrema | win | 2 | 45951 | 3157 | 184191 | 3925 | 46.93× |
| [03](../first/train.scm#L4) | extrema | win | 6 | 68651 | 10142 | 262955 | 12640 | 20.80× |
| [04](../first/train.scm#L5) | extrema | win | 4 | 40841 | 4225 | 163721 | 5249 | 31.19× |
| [05](../first/train.scm#L6) | extrema | win | 2 | 45951 | 2149 | 184191 | 2665 | 69.11× |
| [06](../first/train.scm#L7) | extrema | win | 4 | 40086 | 6702 | 172950 | 8358 | 20.69× |
| [07](../first/train.scm#L8) | extrema | win | 6 | 72741 | 12262 | 267045 | 15220 | 17.55× |
| [08](../first/train.scm#L9) | extrema | win | 2 | 43411 | 2322 | 173971 | 2878 | 60.45× |
| [09](../first/train.scm#L10) | extrema | win | 3 | 53606 | 3691 | 214886 | 4587 | 46.85× |
| [10](../first/train.scm#L11) | extrema | win | 3 | 58716 | 3520 | 235356 | 4370 | 53.86× |
| [11](../first/train.scm#L12) | totals | win | 18 | 63839 | 27333 | 255822 | 34037 | 7.52× |
| [12](../first/train.scm#L13) | totals | win | 12 | 60700 | 23017 | 243100 | 28625 | 8.49× |
| [13](../first/train.scm#L14) | totals | win | 30 | 72911 | 66229 | 294171 | 82351 | 3.57× |
| [14](../first/train.scm#L15) | totals | win | 30 | 76632 | 57769 | 305312 | 72021 | 4.24× |
| [15](../first/train.scm#L16) | totals | win | 20 | 64504 | 35459 | 258552 | 44191 | 5.85× |
| [16](../first/train.scm#L17) | totals | win | 18 | 69535 | 39467 | 278815 | 49207 | 5.67× |
| [17](../first/train.scm#L18) | totals | win | 18 | 59048 | 29945 | 236072 | 37337 | 6.32× |
| [18](../first/train.scm#L19) | totals | win | 20 | 84494 | 46619 | 338702 | 58131 | 5.83× |
| [19](../first/train.scm#L20) | totals | win | 12 | 63734 | 28279 | 254326 | 35405 | 7.18× |
| [20](../first/train.scm#L21) | totals | win | 30 | 74743 | 57909 | 297681 | 71941 | 4.14× |
