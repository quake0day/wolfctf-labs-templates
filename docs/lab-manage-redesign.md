# /labs/manage Redesign Brief

## Why the current layout underperforms

1. **Fragmented navigation makes orientation hard** – Listing labs and courses in a narrow left rail with a tab switch hides half the data at any moment. Faculty must context-switch between "Labs" and "Courses" tabs just to check which course a lab belongs to before opening it, and the fixed width rail truncates long course names.
2. **Creation and editing compete for vertical real estate** – When a lab is selected the edit form sits below the new lab form, so the primary task (editing) is pushed far down the page. Saving after scrolling through AI helpers, Markdown content, version history, and file management requires repeated trips up and down a tall column.
3. **AI tooling lacks clear entry points** – The AI sections are buried inside long forms with minimal framing, and the CTA to scroll there is easy to miss. Instructors need to understand what each AI block does before triggering long-running operations.
4. **Course management is an afterthought** – Creating a course is tucked under the secondary "Courses" tab with little context about why courses matter. Faculty cannot see which labs are grouped by course and reorder them while also adding new courses without bouncing around the interface.
5. **Feedback and metadata are scattered** – Success or error banners sit above the entire layout while key lab metadata (visibility state, template description, shared folder path) are scattered throughout the form. The lack of a persistent summary makes it easy to miss the current lab status.

## Proposed experience

1. **Workspace shell with two columns** – Introduce a persistent left navigator that combines course groupings, search, and quick actions. The right workspace becomes a scrollable stack where the active lab editor lives above supportive tools, so instructors always see the context of what they are editing.
2. **Edit-first workflow** – When a lab is selected, surface a summary header with status, template, and shared folder details, followed by tabbed content for Basic details, Markdown content + AI helpers, and Resources (versions and images). The creation form moves into a collapsible card beneath the editor so it is reachable but never displaces the active editing task.
3. **Structured AI assistance** – Wrap AI helpers in their own sub-panels with concise descriptions, prominent actions, and inline validation so faculty understand prerequisites (e.g., fill in lab ID/title) and see streaming results without scrolling away from the editor.
4. **Integrated course administration** – Keep the course catalog visible in a dedicated management card in the workspace column. From here faculty can review existing courses and add new ones without leaving the lab list, reinforcing the relationship between courses and lab ordering.
5. **Actionable feedback** – Use localized status chips and inline helper text within each panel while keeping the global success/error banners at the top of the workspace. This reduces the chance of missing critical feedback and keeps the instructor oriented while making edits or running AI tasks.

## Key layout modules

- **Navigator rail (left)**: breadcrumb-style header, global search, grouped lab list with inline reorder/hide controls, and course-aware "New lab" quick action.
- **Edit workspace (top-right)**: lab summary bar, tabbed editor (Basic details, Content & AI, Resources) with sticky action row for Save/Preview/Delete.
- **Creation card (mid-right)**: collapsible panel for drafting a new lab, including AI designer and Markdown editor, with guidance about default folders and templates.
- **Course management card (bottom-right)**: compact list of courses with IDs/descriptions and an inline form to create additional courses.
- **Feedback system**: global banners for API errors/success, inline helper text for AI operations, and badges for visibility/ordering context.

This structure keeps every existing capability—lab listing, creation, editing, reordering, AI authoring, version history, shared asset management, and course creation—while drastically reducing scrolling and tab toggling. Faculty can move from browsing to editing to authoring new labs without losing context.
