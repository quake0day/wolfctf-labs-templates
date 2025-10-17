# BadgerCTF Product Site - Design Guidelines

> **IMPORTANT**: Before making any visual changes to this website, read this document to understand and maintain the BadgerCTF brand identity.

## Table of Contents
1. [Brand Philosophy](#brand-philosophy)
2. [Color Palette](#color-palette)
3. [Typography](#typography)
4. [Visual Elements](#visual-elements)
5. [Component Patterns](#component-patterns)
6. [Layout Principles](#layout-principles)
7. [Animation & Effects](#animation--effects)

---

## Brand Philosophy

BadgerCTF is a cybersecurity competition and educational platform. The visual style should convey:

- **Power & Professionalism** (from the black/white logo contrast)
- **Innovation & Technology** (driven by primary purple #9D0590)
- **High Contrast & Readability** (suitable for code terminals and dark interfaces)

**Core Aesthetic**: **Cyberpunk + CTF Security + High-Contrast Tech Purple**

---

## Color Palette

### Primary Colors

| Usage | Color Name | HEX | RGB | Description |
|-------|------------|-----|-----|-------------|
| Primary | Primary Purple | `#9D0590` | `rgb(157, 5, 144)` | Main visual, buttons, links, logo accents |
| Primary Dark | Primary Purple Dark | `#6E0465` | `rgb(110, 4, 101)` | Hover/Active states, gradient start |
| Primary Light | Primary Purple Light | `#C93BC5` | `rgb(201, 59, 197)` | Highlight gradient, icon highlights |

### Accent Colors

| Usage | Color Name | HEX | RGB | Description |
|-------|------------|-----|-----|-------------|
| Accent | Accent Yellow | `#FFB703` | `rgb(255, 183, 3)` | Warning or active state prompts |
| Success | Success Green | `#00C48C` | `rgb(0, 196, 140)` | Success states, positive actions |
| Error | Error Red | `#E63946` | `rgb(230, 57, 70)` | Error states, alerts |
| Terminal | Terminal Green | `#9BEF7F` | `rgb(155, 239, 127)` | Simulates security/hacker terminal feel |

### Neutral Colors

| Usage | Color Name | HEX | RGB | Description |
|-------|------------|-----|-----|-------------|
| Background | Background Main | `#1B1B1E` | `rgb(27, 27, 30)` | Main page background (deep gray near black) |
| Surface | Background Surface | `#2A2A2E` | `rgb(42, 42, 46)` | Card, terminal panel backgrounds |
| Border | Border/Divider | `#3C3C40` | `rgb(60, 60, 64)` | Module dividers, borders |
| Text Primary | Text Primary | `#FFFFFF` | `rgb(255, 255, 255)` | Main text, headings |
| Text Secondary | Text Secondary | `#B5B5B5` | `rgb(181, 181, 181)` | Secondary descriptions |
| Link | Link Color | `#C93BC5` | `rgb(201, 59, 197)` | Links (glows on hover) |

### Gradients

```css
/* Primary Gradient - Buttons, Title Decorations */
background: linear-gradient(90deg, #9D0590, #C93BC5);

/* Hero Gradient - Full Purple Range */
background: linear-gradient(135deg, #6E0465 0%, #9D0590 50%, #C93BC5 100%);

/* Terminal Gradient - Green Success */
background: linear-gradient(135deg, #00C48C 0%, #9BEF7F 100%);
```

---

## Typography

### Font Families

**Recommended Font Stacks** (English):
- Primary: `"Orbitron", "Rajdhani", "Montserrat", sans-serif`
- Body: `"Inter", "Roboto", system-ui, sans-serif`
- Code/Terminal: `"Fira Code", "JetBrains Mono", monospace`

### Font Sizes & Hierarchy

```css
/* Headings */
h1: 2.5rem - 3rem   /* Hero titles */
h2: 2rem - 2.25rem  /* Section titles */
h3: 1.5rem - 1.75rem /* Subsection titles */

/* Body Text */
p: 1rem - 1.125rem  /* Regular paragraphs */
small: 0.875rem     /* Secondary text */

/* Special */
.hero-text: 1.1rem - 1.25rem  /* Hero descriptions */
```

### Text Colors by Context

```css
/* Headings */
h1, h2, h3 { color: #FFFFFF; }

/* Body text */
p { color: #B5B5B5; }

/* Links */
a {
  color: #C93BC5;
  text-decoration: none;
}

a:hover {
  box-shadow: 0 0 12px rgba(201, 59, 197, 0.6);
}
```

---

## Visual Elements

### Cards & Containers

#### Standard Card
```css
.card {
  background: #2A2A2E;
  border: 1px solid #3C3C40;
  border-radius: 8px;
  padding: 2rem;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.3);
}
```

#### Accent Card (with left border)
```css
.accent-card {
  background: #2A2A2E;
  border-left: 4px solid #9D0590; /* or #00C48C, #FFB703 */
  border-radius: 8px;
  padding: 2rem;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.3);
}
```

#### Featured Highlight Box
```css
.featured-box {
  background: linear-gradient(135deg, #6E0465 0%, #9D0590 50%, #C93BC5 100%);
  border-radius: 16px;
  padding: 3rem;
  box-shadow: 0 0 24px rgba(157, 5, 144, 0.4);
}
```

### Buttons

#### Primary Button
```css
.btn-primary {
  background: #9D0590;
  color: #FFFFFF;
  padding: 0.75rem 1.5rem;
  border-radius: 6px;
  border: none;
  font-weight: 600;
  transition: all 0.3s ease;
}

.btn-primary:hover {
  background: #6E0465;
  box-shadow: 0 0 12px rgba(201, 59, 197, 0.6);
  transform: translateY(-2px);
}
```

#### Secondary Button
```css
.btn-secondary {
  background: transparent;
  color: #C93BC5;
  padding: 0.75rem 1.5rem;
  border: 2px solid #9D0590;
  border-radius: 6px;
  font-weight: 600;
  transition: all 0.3s ease;
}

.btn-secondary:hover {
  background: rgba(157, 5, 144, 0.1);
  border-color: #C93BC5;
}
```

### Badges & Tags

#### Numbered Badge (Steps)
```css
.numbered-badge {
  width: 40px;
  height: 40px;
  background: #9D0590;
  color: #FFFFFF;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-weight: bold;
  font-size: 1.2rem;
  box-shadow: 0 0 12px rgba(157, 5, 144, 0.6); /* Purple glow */
}
```

#### Terminal Badge
```css
.terminal-badge {
  background: #9BEF7F;
  color: #1B1B1E;
  /* Same structure as numbered-badge */
}
```

### Icon Containers

```css
.icon-gradient-box {
  width: 80px;
  height: 80px;
  background: linear-gradient(135deg, #6E0465 0%, #9D0590 100%);
  border-radius: 16px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 2.5rem;
  box-shadow: 0 0 16px rgba(157, 5, 144, 0.4);
}
```

---

## Component Patterns

### Split Layout (Image Left, Content Right)

```html
<section class="section">
  <div class="container split">
    <div style="flex: 1;">
      <!-- Gradient visual or image -->
      <div style="background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                  padding: 3rem;
                  border-radius: 12px;
                  height: 100%;
                  display: flex;
                  align-items: center;
                  justify-content: center;">
        <!-- Icon or content -->
      </div>
    </div>
    <div style="flex: 1.5;">
      <!-- Text content, lists -->
    </div>
  </div>
</section>
```

### Horizontal Cards Layout

```html
<div style="display: flex; gap: 1.5rem;">
  <div style="flex: 1;
              background: #2A2A2E;
              padding: 2rem;
              border-radius: 8px;
              border-left: 4px solid #00C48C;
              box-shadow: 0 4px 12px rgba(0,0,0,0.3);">
    <h3 style="color: #00C48C;">Feature Title</h3>
    <p style="color: #B5B5B5;">Description text</p>
  </div>
  <!-- Repeat for more cards -->
</div>
```

### Numbered Steps Layout

```html
<div style="display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 2rem;
            align-items: stretch;">
  <div style="position: relative; display: flex;">
    <!-- Numbered badge -->
    <div style="position: absolute;
                top: -10px;
                left: -10px;
                width: 40px;
                height: 40px;
                background: #9D0590;
                color: white;
                border-radius: 50%;
                z-index: 1;
                box-shadow: 0 0 12px rgba(157, 5, 144, 0.6);">1</div>
    <!-- Card content -->
    <div style="background: #2A2A2E;
                padding: 2rem;
                padding-top: 2.5rem;
                border: 1px solid #3C3C40;
                flex: 1;">
      <h3 style="color: #FFFFFF;">Step Title</h3>
      <p style="color: #B5B5B5;">Description</p>
    </div>
  </div>
  <!-- Repeat for more steps -->
</div>
```

### Icon Grid Layout

```html
<div style="display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 2rem;">
  <div style="text-align: center;">
    <div style="width: 80px;
                height: 80px;
                margin: 0 auto 1rem;
                background: linear-gradient(135deg, #6E0465 0%, #9D0590 100%);
                border-radius: 16px;
                box-shadow: 0 0 16px rgba(157, 5, 144, 0.4);">
      📝 <!-- Icon/Emoji -->
    </div>
    <h3 style="color: #FFFFFF;">Feature Title</h3>
    <p style="color: #B5B5B5;">Description</p>
  </div>
  <!-- Repeat for more items -->
</div>
```

---

## Layout Principles

### Section Backgrounds

Alternate between light and dark sections for visual rhythm:

```css
/* Standard section */
.section {
  background: #1B1B1E;
  padding: 4rem 0;
}

/* Alternate section */
.section.alt {
  background: rgba(42, 42, 46, 0.5);
  padding: 4rem 0;
}
```

### Container Widths

```css
.container {
  max-width: 1200px;
  margin: 0 auto;
  padding: 0 2rem;
}

/* For centered content blocks */
.content-block {
  max-width: 800px;
  margin: 0 auto;
}
```

### Spacing Scale

Use consistent spacing throughout:

```
4px   - 0.25rem
8px   - 0.5rem
12px  - 0.75rem
16px  - 1rem
24px  - 1.5rem
32px  - 2rem
48px  - 3rem
64px  - 4rem
```

---

## Animation & Effects

### Glow Effects

#### Purple Glow (Primary)
```css
box-shadow: 0 0 12px rgba(157, 5, 144, 0.6);
```

#### Light Purple Glow
```css
box-shadow: 0 0 16px rgba(201, 59, 197, 0.4);
```

#### Soft Purple Aura (Large)
```css
box-shadow: 0 0 24px rgba(157, 5, 144, 0.4);
```

### Hover Transitions

```css
transition: all 0.3s ease;

/* On hover */
transform: translateY(-2px);
box-shadow: 0 0 16px rgba(201, 59, 197, 0.6);
```

### Gradient Text Effect

```css
.gradient-text {
  background: linear-gradient(90deg, #9D0590, #C93BC5);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
}
```

### Radial Background Glow

Add to page backgrounds for cyberpunk atmosphere:

```css
background: radial-gradient(circle at 30% 80%, rgba(157,5,144,0.25), transparent 60%);
```

---

## Best Practices

### DO ✅

- **Use dark backgrounds** (#2A2A2E, #1B1B1E) for cards and sections
- **Apply purple glow effects** to interactive elements and highlights
- **Maintain high contrast** between text and backgrounds
- **Use gradient icons** with purple tones for visual interest
- **Apply consistent spacing** from the spacing scale
- **Keep terminal green** (#9BEF7F) for terminal/code aesthetics
- **Use box-shadow** for depth (dark shadows with purple glow)

### DON'T ❌

- **Don't use bright white backgrounds** - maintains cyberpunk aesthetic
- **Don't use pure black** (#000000) - use #1B1B1E instead
- **Don't mix too many accent colors** in one section
- **Don't use thin borders** - prefer 2px+ or glow effects
- **Don't forget mobile responsiveness** - test all layouts
- **Don't use low-contrast text** on dark backgrounds

---

## Examples from Current Site

### AI-Assisted Learning Section (Featured)
```css
background: linear-gradient(135deg, #6E0465 0%, #9D0590 50%, #C93BC5 100%);
padding: 3rem;
border-radius: 16px;
box-shadow: 0 0 24px rgba(157, 5, 144, 0.4);
```

**Inner cards:**
```css
background: rgba(42, 42, 46, 0.8);
padding: 1.5rem;
border: 1px solid rgba(201, 59, 197, 0.3);
backdrop-filter: blur(10px);
```

### Virtual Environments Section
```css
/* Card style */
background: #2A2A2E;
border-left: 4px solid #00C48C; /* or #9D0590, #FFB703 */
border-radius: 8px;
box-shadow: 0 4px 12px rgba(0, 0, 0, 0.3);
```

---

## Development Notes

### CSS Variables Setup (Recommended)

```css
:root {
  /* Primary Colors */
  --primary: #9D0590;
  --primary-dark: #6E0465;
  --primary-light: #C93BC5;

  /* Accent Colors */
  --accent: #FFB703;
  --success: #00C48C;
  --error: #E63946;
  --terminal: #9BEF7F;

  /* Neutral Colors */
  --bg-main: #1B1B1E;
  --bg-surface: #2A2A2E;
  --border: #3C3C40;
  --text-primary: #FFFFFF;
  --text-secondary: #B5B5B5;

  /* Effects */
  --glow-purple: 0 0 12px rgba(157, 5, 144, 0.6);
  --shadow-dark: 0 4px 12px rgba(0, 0, 0, 0.3);
}
```

### Accessibility Considerations

- Minimum contrast ratio: 4.5:1 for normal text, 3:1 for large text
- Glow effects should not be the only indicator of state
- Provide text alternatives for icon-only buttons
- Test with screen readers and keyboard navigation

---

## Version History

- **v1.0** (2025-01-17): Initial design guidelines based on BadgerCTF brand identity
- Applied to Features page with comprehensive color system
- Established cyberpunk + CTF security aesthetic

---

## Contact

For design questions or clarifications:
- **Email**: support@badgerctf.com
- **Reference**: This document should be consulted before any visual updates

---

**Remember**: Consistency is key. When in doubt, refer to existing implementations in the Features page (`/features`) as the reference implementation.
