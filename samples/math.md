# Math

LaTeX math, rendered with KaTeX following GitHub's rules.

## Inline math

Wrap math in single dollar signs to keep it in the sentence: the area of a circle is $A = \pi r^2$, and Euler's identity is $e^{i\pi} + 1 = 0$.

The backtick form, $`\sqrt{x^2 + y^2}`$, is handy when the formula contains characters Markdown would otherwise interpret.

## Display math

Double dollar signs put an equation on its own line:

$$
\int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}
$$

## The math fence

A fenced code block with the `math` language works too:

```math
\sum_{n=1}^{\infty} \frac{1}{n^2} = \frac{\pi^2}{6}
```

## Fractions, roots and exponents

$$
x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a}
\qquad
\sqrt[3]{27} = 3
\qquad
2^{10} = 1024
$$

## Greek letters and symbols

$\alpha, \beta, \gamma, \delta, \varepsilon, \theta, \lambda, \mu, \pi, \sigma, \omega, \Gamma, \Delta, \Sigma, \Omega$

$\leq \; \geq \; \neq \; \approx \; \infty \; \forall \; \exists \; \in \; \subset \; \cup \; \cap \; \to \; \Rightarrow$

## Sets and number systems

$\mathbb{N} \subset \mathbb{Z} \subset \mathbb{Q} \subset \mathbb{R} \subset \mathbb{C}$

## Matrices

$$
A = \begin{pmatrix} 1 & 2 \\ 3 & 4 \end{pmatrix},
\qquad
\det(A) = \begin{vmatrix} 1 & 2 \\ 3 & 4 \end{vmatrix} = -2
$$

## Aligned equations

$$
\begin{aligned}
(a + b)^2 &= (a + b)(a + b) \\
          &= a^2 + ab + ba + b^2 \\
          &= a^2 + 2ab + b^2
\end{aligned}
$$

## Piecewise functions

$$
|x| = \begin{cases}
  x  & \text{if } x \ge 0 \\
  -x & \text{if } x < 0
\end{cases}
$$

## Calculus

$$
\frac{d}{dx}\left( \int_a^x f(t)\,dt \right) = f(x)
\qquad
\lim_{x \to 0} \frac{\sin x}{x} = 1
$$

## Math in a table

| Shape | Area | Perimeter |
|---|---|---|
| Square | $s^2$ | $4s$ |
| Circle | $\pi r^2$ | $2\pi r$ |
| Triangle | $\tfrac{1}{2} b h$ | $a + b + c$ |

## Dollar signs that aren't math

Prices stay plain text: a coffee costs $4 and a sandwich costs $9. A literal dollar sign can also be escaped: \$100.
