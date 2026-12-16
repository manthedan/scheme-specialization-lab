# Frozen transfer run

Each input links to the exact Scheme source. A win requires an old compiler miss, 46 correct comparisons, a checked certificate, cheaper execution at ten items and growth within 2.3× on every doubling in both sweeps.

| Group | Programs | New wins | Old plans | Cheaper at 8 | Median work ratio at 10 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Development | 20 | 20 | 0 | 20 | 13.02× |
| Extrema | 20 | 20 | 0 | 20 | 50.61× |
| Totals | 20 | 20 | 0 | 20 | 5.12× |
| Combined | 20 | 20 | 0 | 20 | 11.93× |
| Stretch | 20 | 5 | 0 | 5 | 1.00× |
| Holdout | 80 | 65 | 0 | 65 | 9.62× |

The median above includes declines at 1×, representing execution of the original. Among wins alone the median was 12.83×.

One local timing sample on the wins, in microseconds. Median discovery and emission took 156, median original execution took 6798, and median generated execution took 640. Adding setup to execution was cheaper in 65 of 65 wins. These timings are diagnostic and excluded from scoring.

## Holdout

| Source | Group | Result | Slots | Original 8 | New 8 | Original 10 | New 10 | Ratio |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [01](test.scm#L2) | extrema | win | 2 | 71466 | 2690 | 286506 | 3338 | 85.83× |
| [02](test.scm#L3) | extrema | win | 1 | 38301 | 1583 | 153501 | 1963 | 78.20× |
| [03](test.scm#L4) | extrema | win | 6 | 58716 | 6858 | 235356 | 8526 | 27.60× |
| [04](test.scm#L5) | extrema | win | 2 | 38301 | 1461 | 153501 | 1805 | 85.04× |
| [05](test.scm#L6) | extrema | win | 2 | 51051 | 1877 | 204651 | 2325 | 88.02× |
| [06](test.scm#L7) | extrema | win | 2 | 43411 | 2002 | 173971 | 2478 | 70.21× |
| [07](test.scm#L8) | extrema | win | 2 | 48511 | 2850 | 194431 | 3538 | 54.96× |
| [08](test.scm#L9) | extrema | win | 2 | 48511 | 2050 | 194431 | 2538 | 76.61× |
| [09](test.scm#L10) | extrema | win | 6 | 57421 | 10329 | 205645 | 12807 | 16.06× |
| [10](test.scm#L11) | extrema | win | 6 | 51066 | 4778 | 204666 | 5926 | 34.54× |
| [11](test.scm#L12) | extrema | win | 2 | 59476 | 3762 | 238420 | 4678 | 50.97× |
| [12](test.scm#L13) | extrema | win | 2 | 71466 | 3170 | 286506 | 3938 | 72.75× |
| [13](test.scm#L14) | extrema | win | 1 | 43411 | 1596 | 173971 | 1976 | 88.04× |
| [14](test.scm#L15) | extrema | win | 4 | 38291 | 3745 | 153491 | 4649 | 33.02× |
| [15](test.scm#L16) | extrema | win | 3 | 61256 | 3931 | 245576 | 4887 | 50.25× |
| [16](test.scm#L17) | extrema | win | 2 | 54376 | 3762 | 217960 | 4678 | 46.59× |
| [17](test.scm#L18) | extrema | win | 2 | 49836 | 3780 | 198060 | 4720 | 41.96× |
| [18](test.scm#L19) | extrema | win | 3 | 48516 | 3280 | 194436 | 4070 | 47.77× |
| [19](test.scm#L20) | extrema | win | 6 | 61256 | 6426 | 245576 | 7986 | 30.75× |
| [20](test.scm#L21) | extrema | win | 2 | 56606 | 4416 | 227870 | 5504 | 41.40× |
| [21](test.scm#L22) | totals | win | 20 | 73358 | 41779 | 294158 | 52091 | 5.65× |
| [22](test.scm#L23) | totals | win | 12 | 71319 | 23335 | 285847 | 29075 | 9.83× |
| [23](test.scm#L24) | totals | win | 30 | 73577 | 59689 | 295049 | 73921 | 3.99× |
| [24](test.scm#L25) | totals | win | 30 | 81809 | 72809 | 328337 | 90981 | 3.61× |
| [25](test.scm#L26) | totals | win | 18 | 63559 | 28353 | 255111 | 35317 | 7.22× |
| [26](test.scm#L27) | totals | win | 12 | 60650 | 24667 | 249898 | 30795 | 8.11× |
| [27](test.scm#L28) | totals | win | 12 | 66664 | 29039 | 268136 | 36235 | 7.40× |
| [28](test.scm#L29) | totals | win | 18 | 70016 | 35085 | 280832 | 43737 | 6.42× |
| [29](test.scm#L30) | totals | win | 12 | 63934 | 28399 | 250886 | 35265 | 7.11× |
| [30](test.scm#L31) | totals | win | 20 | 68764 | 37539 | 275612 | 46791 | 5.89× |
| [31](test.scm#L32) | totals | win | 30 | 80446 | 66879 | 323256 | 83451 | 3.87× |
| [32](test.scm#L33) | totals | win | 30 | 82363 | 78669 | 329657 | 98341 | 3.35× |
| [33](test.scm#L34) | totals | win | 30 | 85662 | 57889 | 343436 | 72161 | 4.76× |
| [34](test.scm#L35) | totals | win | 30 | 86610 | 67839 | 347520 | 84651 | 4.11× |
| [35](test.scm#L36) | totals | win | 30 | 88898 | 67449 | 362818 | 84121 | 4.31× |
| [36](test.scm#L37) | totals | win | 30 | 83565 | 64729 | 342685 | 81001 | 4.23× |
| [37](test.scm#L38) | totals | win | 30 | 82726 | 63509 | 331814 | 79201 | 4.19× |
| [38](test.scm#L39) | totals | win | 12 | 61109 | 20035 | 244917 | 24955 | 9.81× |
| [39](test.scm#L40) | totals | win | 30 | 80664 | 72429 | 323880 | 90281 | 3.59× |
| [40](test.scm#L41) | totals | win | 18 | 67675 | 38697 | 263387 | 48037 | 5.48× |
| [41](test.scm#L42) | combined | win | 18 | 61399 | 26008 | 247583 | 32896 | 7.53× |
| [42](test.scm#L43) | combined | win | 8 | 58369 | 8748 | 225793 | 10882 | 20.75× |
| [43](test.scm#L44) | combined | win | 12 | 56429 | 11023 | 226157 | 13791 | 16.40× |
| [44](test.scm#L45) | combined | win | 12 | 49199 | 11340 | 197167 | 14308 | 13.78× |
| [45](test.scm#L46) | combined | win | 12 | 61312 | 16634 | 245992 | 21328 | 11.53× |
| [46](test.scm#L47) | combined | win | 12 | 52279 | 14397 | 210323 | 18085 | 11.63× |
| [47](test.scm#L48) | combined | win | 24 | 57822 | 37223 | 236446 | 47237 | 5.01× |
| [48](test.scm#L49) | combined | win | 18 | 55564 | 15351 | 222732 | 19355 | 11.51× |
| [49](test.scm#L50) | combined | win | 18 | 57206 | 24711 | 232950 | 31283 | 7.45× |
| [50](test.scm#L51) | combined | win | 6 | 64428 | 10181 | 258076 | 12959 | 19.91× |
| [51](test.scm#L52) | combined | win | 12 | 53930 | 16759 | 215850 | 20943 | 10.31× |
| [52](test.scm#L53) | combined | win | 4 | 55149 | 3636 | 221037 | 4508 | 49.03× |
| [53](test.scm#L54) | combined | win | 12 | 62564 | 15838 | 248084 | 20272 | 12.24× |
| [54](test.scm#L55) | combined | win | 18 | 57626 | 20694 | 232369 | 26208 | 8.87× |
| [55](test.scm#L56) | combined | win | 18 | 58991 | 19946 | 236399 | 25066 | 9.43× |
| [56](test.scm#L57) | combined | win | 12 | 53774 | 10250 | 215566 | 12898 | 16.71× |
| [57](test.scm#L58) | combined | win | 24 | 59383 | 21797 | 238019 | 27861 | 8.54× |
| [58](test.scm#L59) | combined | win | 9 | 62678 | 9569 | 251222 | 12087 | 20.78× |
| [59](test.scm#L60) | combined | win | 4 | 55477 | 5725 | 222325 | 7109 | 31.27× |
| [60](test.scm#L61) | combined | win | 12 | 55669 | 13317 | 222709 | 17361 | 12.83× |
| [61](test.scm#L62) | stretch | declined · open family of path observations | – | 51056 | – | 204656 | – | – |
| [62](test.scm#L63) | stretch | declined · open family of path observations | – | 77492 | – | 310676 | – | – |
| [63](test.scm#L64) | stretch | win | 1 | 43406 | 1159 | 173966 | 1433 | 121.40× |
| [64](test.scm#L65) | stretch | declined · item-dependent direction | – | 51071 | – | 204671 | – | – |
| [65](test.scm#L66) | stretch | declined · open family of path observations | – | 61256 | – | 245576 | – | – |
| [66](test.scm#L67) | stretch | declined · open family of path observations | – | 67203 | – | 269571 | – | – |
| [67](test.scm#L68) | stretch | win | 24 | 55664 | 25667 | 222704 | 32599 | 6.83× |
| [68](test.scm#L69) | stretch | win | 8 | 47489 | 7110 | 190337 | 8886 | 21.42× |
| [69](test.scm#L70) | stretch | declined · open family of path observations | – | 62945 | – | 252191 | – | – |
| [70](test.scm#L71) | stretch | win | 6 | 45956 | 5629 | 184196 | 6993 | 26.34× |
| [71](test.scm#L72) | stretch | win | 6 | 59669 | 7251 | 239125 | 9053 | 26.41× |
| [72](test.scm#L73) | stretch | declined · open family of path observations | – | 57699 | – | 231267 | – | – |
| [73](test.scm#L74) | stretch | declined · item-dependent direction | – | 48491 | – | 194411 | – | – |
| [74](test.scm#L75) | stretch | declined · item-dependent direction | – | 65014 | – | 260598 | – | – |
| [75](test.scm#L76) | stretch | declined · open family of path observations | – | 69661 | – | 279325 | – | – |
| [76](test.scm#L77) | stretch | declined · item-dependent direction | – | 38301 | – | 153501 | – | – |
| [77](test.scm#L78) | stretch | declined · item-dependent direction | – | 79186 | – | 312930 | – | – |
| [78](test.scm#L79) | stretch | declined · item-dependent direction | – | 67044 | – | 268772 | – | – |
| [79](test.scm#L80) | stretch | declined · open family of path observations | – | 61256 | – | 245576 | – | – |
| [80](test.scm#L81) | stretch | declined · open family of path observations | – | 63059 | – | 252755 | – | – |

## Development

| Source | Group | Result | Slots | Original 8 | New 8 | Original 10 | New 10 | Ratio |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [01](train.scm#L2) | extrema | win | 2 | 43391 | 2197 | 173951 | 2725 | 63.84× |
| [02](train.scm#L3) | extrema | win | 2 | 45951 | 3157 | 184191 | 3925 | 46.93× |
| [03](train.scm#L4) | extrema | win | 6 | 68651 | 10142 | 262955 | 12640 | 20.80× |
| [04](train.scm#L5) | extrema | win | 4 | 40841 | 4225 | 163721 | 5249 | 31.19× |
| [05](train.scm#L6) | extrema | win | 2 | 45951 | 2149 | 184191 | 2665 | 69.11× |
| [06](train.scm#L7) | extrema | win | 4 | 40086 | 6702 | 172950 | 8358 | 20.69× |
| [07](train.scm#L8) | extrema | win | 6 | 72741 | 12262 | 267045 | 15220 | 17.55× |
| [08](train.scm#L9) | extrema | win | 2 | 43411 | 2322 | 173971 | 2878 | 60.45× |
| [09](train.scm#L10) | extrema | win | 3 | 53606 | 3691 | 214886 | 4587 | 46.85× |
| [10](train.scm#L11) | extrema | win | 3 | 58716 | 3520 | 235356 | 4370 | 53.86× |
| [11](train.scm#L12) | totals | win | 18 | 63839 | 27333 | 255822 | 34037 | 7.52× |
| [12](train.scm#L13) | totals | win | 12 | 60700 | 23017 | 243100 | 28625 | 8.49× |
| [13](train.scm#L14) | totals | win | 30 | 72911 | 66229 | 294171 | 82351 | 3.57× |
| [14](train.scm#L15) | totals | win | 30 | 76632 | 57769 | 305312 | 72021 | 4.24× |
| [15](train.scm#L16) | totals | win | 20 | 64504 | 35459 | 258552 | 44191 | 5.85× |
| [16](train.scm#L17) | totals | win | 18 | 69535 | 39467 | 278815 | 49207 | 5.67× |
| [17](train.scm#L18) | totals | win | 18 | 59048 | 29945 | 236072 | 37337 | 6.32× |
| [18](train.scm#L19) | totals | win | 20 | 84494 | 46619 | 338702 | 58131 | 5.83× |
| [19](train.scm#L20) | totals | win | 12 | 63734 | 28279 | 254326 | 35405 | 7.18× |
| [20](train.scm#L21) | totals | win | 30 | 74743 | 57909 | 297681 | 71941 | 4.14× |
