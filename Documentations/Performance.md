# Mask memory and update time

Version 0.2.0 stores a single row or column for an axis-aligned fade. A diagonal
or perimeter fade still needs a two-dimensional image, but only one byte per pixel.

## Bitmap storage for one 402 × 874 pt view at 3×

| Mask | 0.1.0 | 0.2.0 |
| --- | ---: | ---: |
| Bottom | 12,753,408 B | 2,622 B |
| Leading | 12,753,408 B | 1,206 B |
| Diagonal | 12,753,408 B | 3,162,132 B |
| Perimeter | 12,753,408 B | 3,162,132 B |

The benchmark reads `bytesPerRow × height` from the image installed on the
filter, including row padding. This measures bitmap storage, not process memory.

## Five diagonal masks fit in the cache. Six do not.

| Repeating sequence | 0.1.0 | 0.2.0 |
| --- | ---: | ---: |
| Five diagonal masks | 12.86 µs/update | 0.90 µs/update |
| Six diagonal masks | 12.89 µs/update | 234.37 µs/update |

The 0.1.0 cache had no explicit byte limit and kept all six masks in these runs.
The 0.2.0 cache retains up to 16 MiB of bitmaps. Five masks take about 15.1 MiB.
With no other view holding the sixth, the renderer must regenerate one mask per
cycle. When animating blur strength alone, keep the fade geometry constant and
vary `radius` to reuse the installed image.

These are synchronous UIKit update times, not frame times. The test warms each
sequence, then takes nine samples of ten cycles. Each cell reports the median
of three launches’ medians. Measurements used Release builds on an Apple M4 Pro
with Xcode 27.3 and the iOS 27.3 iPhone 17 Pro simulator. Device results will vary.

## Reproduce the comparison

From the repository root at the candidate commit, run the following in Bash.
Use the same 3× simulator for both revisions. The [benchmark](MaskBenchmark.swift)
runs only in temporary copies, outside the normal test suite.

```bash
set -eo pipefail
work=$(mktemp -d)
for ref in 0.1.0 HEAD; do
    mkdir "$work/$ref"
    git archive "$ref" Package.swift Sources Plugins Tests | tar -xf - -C "$work/$ref"
    cp Documentations/MaskBenchmark.swift "$work/$ref/Tests/VariablurTests/"
done
for ref in 0.1.0 HEAD HEAD 0.1.0 0.1.0 HEAD; do
    echo "$ref"
    (
        cd "$work/$ref"
        xcodebuild test -scheme Variablur-Package -configuration Release \
            -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=latest' \
            -parallel-testing-enabled NO -enableCodeCoverage NO ENABLE_TESTABILITY=YES \
            '-only-testing:VariablurTests/measureMaskUpdates()' \
            -derivedDataPath "$work/$ref-build" | grep -E 'Mask bytes:|Mask cycle:'
    )
done
rm -rf "$work"
```
