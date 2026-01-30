# Crypto VAR + DCC-GARCH (Financial Econometrics)

Multivariate dependence and time-varying correlation in cryptocurrency returns using VAR(1), Granger causality, IRF/FEVD, and DCC-GARCH(1,1).

## Methods
- Descriptive statistics
- Correlation matrix + heatmap
- VAR(1)
- Granger causality + network plot
- Impulse Response Function (IRF)
- Forecast Error Variance Decomposition (FEVD)
- DCC-GARCH(1,1) dynamic correlations + 1-step forecast

## Data
Place your dataset at:

- `data/crypto.csv`

Required columns:
- `timestamp` (date-time)
- `symbol` (BTC, ETH, BNB, XRP, DOGE)
- `return` (return at your sampling frequency)

> The `data/` folder is tracked, but data files are ignored by `.gitignore`.

## How to run
In R:

```r
install.packages(c("data.table","vars","ggplot2","reshape2","RColorBrewer","igraph","rmgarch"))
source("src/analysis.R")

crypto-var-dcc-garch/
  src/analysis.R
  data/.gitkeep
  outputs/.gitkeep
  docs/figures/
  README.md
  .gitignore
  LICENSE


---

## 3) Add a LICENSE (MIT)

```bash
cat > LICENSE << 'EOF'
MIT License

Copyright (c) 2026 Nicky Thakurathi

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
