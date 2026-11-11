# Diagrams

Mermaid diagrams are written in a fenced code block with the `mermaid` language. They render offline and follow the light or dark Markdown theme.

## Flowchart

```mermaid
flowchart LR
    Start([Start]) --> Input[/Read input/]
    Input --> Check{Valid?}
    Check -- Yes --> Process[Process data]
    Check -- No --> Error[Show error]
    Error --> Input
    Process --> Store[(Save to database)]
    Store --> Done([Done])
```

## Sequence diagram

```mermaid
sequenceDiagram
    actor User
    participant App
    participant Server
    User->>App: Tap "Sign in"
    App->>Server: POST /login
    alt valid credentials
        Server-->>App: 200 OK + token
        App-->>User: Show home screen
    else invalid credentials
        Server-->>App: 401 Unauthorized
        App-->>User: Show error
    end
```

## Class diagram

```mermaid
classDiagram
    class Shape {
        <<abstract>>
        +area() double
    }
    class Circle {
        +double radius
        +area() double
    }
    class Rectangle {
        +double width
        +double height
        +area() double
    }
    Shape <|-- Circle
    Shape <|-- Rectangle
```

## State diagram

```mermaid
stateDiagram-v2
    [*] --> Draft
    Draft --> Review : submit
    Review --> Draft : request changes
    Review --> Published : approve
    Published --> Archived : archive
    Archived --> [*]
```

## Entity-relationship diagram

```mermaid
erDiagram
    CUSTOMER ||--o{ ORDER : places
    ORDER ||--|{ LINE_ITEM : contains
    PRODUCT ||--o{ LINE_ITEM : "appears in"
    CUSTOMER {
        int id
        string name
        string email
    }
    ORDER {
        int id
        date created_at
    }
```

## Gantt chart

```mermaid
gantt
    title Project plan
    dateFormat YYYY-MM-DD
    section Design
    Research        :done,    d1, 2026-01-05, 7d
    Wireframes      :done,    d2, after d1, 5d
    section Build
    Implementation  :active,  b1, after d2, 14d
    Testing         :         b2, after b1, 7d
    section Launch
    Release         :milestone, after b2, 0d
```

## Pie chart

```mermaid
pie title Time spent
    "Writing" : 45
    "Reviewing" : 25
    "Meetings" : 20
    "Other" : 10
```

## Git graph

```mermaid
gitGraph
    commit
    commit
    branch feature
    checkout feature
    commit
    commit
    checkout main
    commit
    merge feature
    commit
```

## Mindmap

```mermaid
mindmap
  root((Markdown))
    Text
      Bold
      Italic
      Links
    Blocks
      Lists
      Tables
      Code
    Extras
      Diagrams
      Math
      Alerts
```

## Timeline

```mermaid
timeline
    title History of Markdown
    2004 : Markdown created
    2014 : CommonMark spec
    2017 : GitHub Flavored Markdown spec
    2022 : Mermaid and math on GitHub
```

## User journey

```mermaid
journey
    title Writing a document
    section Draft
      Outline ideas: 4: Writer
      Write first draft: 3: Writer
    section Review
      Read feedback: 2: Writer, Reviewer
      Revise: 4: Writer
    section Publish
      Share: 5: Writer
```
