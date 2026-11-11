# Code

## Inline code

Use `git status` to see what changed. Wrap code that contains a backtick in double backticks: ``let s = `value` ``.

## Fenced code with syntax highlighting

### Swift

```swift
struct Greeting {
    let name: String

    func message() -> String {
        "Hello, \(name)!"
    }
}

print(Greeting(name: "World").message())
```

### TypeScript

```typescript
interface User {
  id: number;
  name: string;
}

async function loadUser(id: number): Promise<User> {
  const response = await fetch(`/api/users/${id}`);
  return response.json();
}
```

### Python

```python
from dataclasses import dataclass

@dataclass
class Point:
    x: float
    y: float

    def distance_to(self, other: "Point") -> float:
        return ((self.x - other.x) ** 2 + (self.y - other.y) ** 2) ** 0.5
```

### Rust

```rust
fn main() {
    let numbers = vec![1, 2, 3, 4, 5];
    let total: i32 = numbers.iter().filter(|n| *n % 2 == 1).sum();
    println!("Sum of odd numbers: {total}");
}
```

### Go

```go
package main

import "fmt"

func main() {
    for i := 1; i <= 3; i++ {
        fmt.Printf("Iteration %d\n", i)
    }
}
```

### Shell

```bash
#!/usr/bin/env bash
set -euo pipefail

for file in *.md; do
  echo "Found: $file"
done
```

### SQL

```sql
SELECT name, COUNT(*) AS orders
FROM customers
JOIN orders ON orders.customer_id = customers.id
GROUP BY name
ORDER BY orders DESC
LIMIT 10;
```

### JSON

```json
{
  "name": "example",
  "version": "1.0.0",
  "private": true,
  "tags": ["markdown", "preview"]
}
```

### YAML

```yaml
name: CI
on: [push, pull_request]
jobs:
  test:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - run: make test
```

### HTML and CSS

```html
<button class="primary" type="button">Save</button>
```

```css
.primary {
  background: #1f6feb;
  color: white;
  border-radius: 6px;
}
```

### Diff

```diff
 func total(items: [Item]) -> Double {
-    items.reduce(0) { $0 + $1.price }
+    items.reduce(0) { $0 + $1.price * Double($1.quantity) }
 }
```

## Code without a language

```
Plain text block.
No syntax highlighting, but spacing    is    kept.
```

## Indented code

Four spaces of indentation also make a code block:

    let answer = 42
    print(answer)
