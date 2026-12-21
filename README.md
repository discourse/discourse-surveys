# Discourse Surveys

A comprehensive Discourse plugin for creating interactive surveys with multiple field types. This plugin allows you to embed surveys directly into your posts and collect structured responses from your community members.

## Features

- **Build survey**: Build and edit surveys in the composer, follow-up questions included, without writing markup
- **7 Different Field Types**: Radio buttons, checkboxes, dropdowns, text areas, number selection, star ratings, and thumbs up/down
- **Required/Optional Fields**: Mark fields as required to ensure completion
- **Emoji Support**: Use emojis in your survey options
- **Markdown Support**: Rich text formatting in questions and options
- **User Authentication**: Automatic login prompts for anonymous users
- **Response Tracking**: Prevents duplicate submissions from the same user
- **Permission Aware**: Respects topic and category permissions
- **Mobile Responsive**: Works seamlessly on all devices

## Installation

Follow the [Install a Plugin](https://meta.discourse.org/t/install-a-plugin/19157) guide from Discourse Meta using:

```bash
git clone https://github.com/discourse-org/discourse-surveys.git
```

After installation, enable the plugin in your admin settings:
- Navigate to **Admin → Plugins**
- Find **discourse-surveys** and enable it
- Set `surveys_enabled` to `true` in site settings

## Usage

### Build a survey

1. In the composer, open the **+** menu and select **Build survey**. Admins and members of `surveys_allowed_groups` see this option.
2. Select an answer type under **Add a question**, then write the question. Select **Required** to make the question optional.
   For choice questions, press Enter to move to the next choice. Drag a choice by its handle or select the handle to move it.
3. To ask a follow-up question, select **Add follow-up question** on a star rating or number scale question. Choose when to ask it, for example when the answer is at most 2.
4. Try the survey to check when each follow-up appears. In a narrow composer, select **Preview** to try it and **Edit** to return to your questions. When there’s room, the preview appears beside the questions. Preview answers are never saved.
5. Select **Insert survey**.

In the rich editor, the builder opens inside your post. Select **Insert survey** to turn the form into one survey block, or **Cancel** to leave the post unchanged. To delete an inserted survey, reopen it and click the trash icon in the footer. Saving the post removes the survey from the admin export list but keeps its responses in the database. Finish or cancel the survey before posting. In the Markdown editor, the builder opens in a dialog and inserts markup.

### Edit a survey

Edit the post that holds the survey. In the rich editor, select the survey block, then select **Edit survey**. In the Markdown editor, open **Build survey** again. Change the survey, select **Update survey**, then save the post.

Rewording a question keeps its answers, because the builder gives every question a key and never changes it. Once someone has responded, the editor protects existing questions from deletion and locks their answer types, choices and choice order. You can still add questions or change the wording.

The builder does not open a survey that holds content it would lose, such as text between questions. Edit that survey as markup.

### Write survey markup by hand

The builder writes the markup below. You can also write it yourself.

Wrap the questions in `[survey]` tags:

```markdown
[survey name=my-survey title="Customer feedback"]
<!-- Questions go here -->
[/survey]
```

#### Survey attributes

- `name`: Unique identifier for the survey (defaults to "survey")
- `title`: Optional title displayed at the top of the survey
- `public`: Set visibility (future feature)
- `status`: Survey status (future feature)

#### Question types

Single choice:

```markdown
[radio question="What is your favorite color?"]
- Red
- Blue
- Green
[/radio]
```

Multiple choice:

```markdown
[checkbox question="Which features do you use?"]
- Email notifications
- Mobile app
- API access
[/checkbox]
```

Dropdown:

```markdown
[dropdown question="What is your age group?"]
- Under 18
- 18-34
- 35+
[/dropdown]
```

Long text answer:

```markdown
[textarea question="Please provide detailed feedback:" required=false]
[/textarea]
```

Number scale:

```markdown
[number question="Rate this feature from 1 to 10:" min=1 max=10]
[/number]
```

Number fields default to 1 through 10. A range with more than 100 choices displays a whole-number input. Both bounds are inclusive.

```markdown
[number min="0" max="10000" question="How many licenses do you have?"]
[/number]
```

Star rating:

```markdown
[star question="How would you rate your overall experience?"]
[/star]
```

Thumbs up or down:

```markdown
[thumbs question="Would you recommend this to others?"]
[/thumbs]
```

Put each tag on its own line.

#### Question attributes

- `question`: The question text (required)
- `key`: A stable name for the question. See "Keys" below.
- `show-if`: When to ask the question. See "Ask a follow-up question" below.
- `required`: Whether the question must be answered (`true` or `false`, defaults to `true`)
- `min`, `max`: The range of a number scale (defaults to 1 and 10)
- `class`: Custom CSS class applied to the question's wrapper

#### Ask a follow-up question

Give the rating a key. On the follow-up, use `show-if=setup:lte:2` to ask for a reason when someone selects one or two stars.

```markdown
[survey name=feedback]
[star question="How would you rate setup?" key=setup]
[/star]
[textarea question="Why was your rating low?" key=why show-if=setup:lte:2]
[/textarea]
[/survey]
```

Use an earlier star or number question as the source. Write the rule as `key:operator:integer`. The operators are `lt` (<), `lte` (≤), `eq` (=), `gte` (≥), and `gt` (>). Choose a value within the source range that at least one answer can satisfy. A hidden or unanswered source hides the follow-up. Changing an answer clears any follow-ups that become hidden.

#### Keys

Keep each question's key when editing its wording. Keys are unique within a survey and case-sensitive. Start with a letter and use up to 64 ASCII letters, digits, underscores or hyphens.

For existing surveys, add keys while keeping the wording unchanged, then save before editing the wording. You can also correct one unkeyed question at a time in its original position. Only reword a question if the old answers still mean the same thing. Adding questions leaves those columns blank for previous respondents.

#### Complete example

```markdown
[survey name=product-feedback title="Product feedback"]
[star question="How would you rate setup?" key=setup]
[/star]
[textarea question="Why was your rating low?" key=setup_reason show-if=setup:lte:2]
[/textarea]
[number question="How likely are you to recommend us?" key=recommend min=0 max=10]
[/number]
[radio question="How did you hear about us?" key=source]
- Search engine
- Social media
- A friend
[/radio]
[checkbox question="Which features matter most to you?" key=features]
- Speed
- Security
- Price
[/checkbox]
[dropdown question="How often do you use the product?" key=frequency]
- Daily
- Weekly
- Rarely
[/dropdown]
[thumbs question="Would you buy again?" key=again]
[/thumbs]
[textarea question="Anything else?" key=comments required=false class=large-textarea]
[/textarea]
[/survey]
```

## Advanced Usage

### Using Emojis in Options

```markdown
[radio question="Choose your favorite animal:"]
- 🐈 Cat
- 🐶 Dog
- 🐦 Bird
- 🐠 Fish
[/radio]
```

### Markdown Formatting in Questions

You can use standard Markdown formatting in your survey questions:

```markdown
[radio question="Which **programming language** do you prefer?"]
- JavaScript
- Python
- Ruby
- Go
[/radio]

[checkbox question="Select your *favorite* features:"]
- Speed
- Security
- Ease of use
[/checkbox]

[textarea question="Please read our [guidelines](https://example.com) and provide feedback:"]
[/textarea]
```

Supported formatting:
- **Bold**: `**text**` or `__text__`
- *Italic*: `*text*` or `_text_`
- ~~Strikethrough~~: `~~text~~`
- `Inline code`: `` `code` ``
- [Links](https://example.com): `[text](url)`

### Custom Styling with Classes

You can add a custom CSS class to any survey field using the `class` attribute. This is useful for controlling the appearance of individual fields via custom CSS in your Discourse theme.

```markdown
[survey name=styled-survey]

[textarea question="Your name:" class=small-textarea]
[/textarea]

[textarea question="Detailed feedback:" class=large-textarea]
[/textarea]

[/survey]
```

Then add custom CSS to style those fields:

```css
/* Compact single-line textarea */
.survey-field.small-textarea textarea {
  min-height: 2.5em;
}

/* Larger textarea for detailed responses */
.survey-field.large-textarea textarea {
  min-height: 200px;
}
```

The `class` attribute works on all field types, so you can style any field:

```markdown
[radio question="Pick one:" class=highlighted-field]
- Option A
- Option B
[/radio]
```

### Mixed Required and Optional Fields

```markdown
[survey name=mixed-survey]

[radio question="What is your role?" required=true]
- Developer
- Designer
- Manager
- Other
[/radio]

[textarea question="Any additional thoughts?" required=false]
[/textarea]

[/survey]
```

## User Experience

### For Survey Creators
1. Build your survey with the survey builder in the composer
2. Post it in any topic where you have posting permissions
3. The survey will automatically appear as an interactive form
4. Users can submit responses immediately

### For Survey Respondents
1. Visit the topic containing the survey
2. If not logged in, you'll be prompted to sign in when attempting to respond
3. Fill out the required fields (optional fields can be skipped)
4. Click "Submit" to save your response
5. Once submitted, you'll see a confirmation message and cannot submit again

## Admin Dashboard

Administrators can manage surveys from the admin panel at **Admin → Plugins → Discourse Surveys**.

### Survey Management
- View all surveys across the site with their name, topic, field count, and response count
- Results are paginated (50 per page) with automatic loading as you scroll

### CSV Export
- Export survey responses as a CSV file for any survey that has received responses
- The CSV includes each respondent's username, email, and their answers to all fields
- Click the **Export CSV** button next to any survey with responses to download

## Permissions and Security

- **Login Required**: Anonymous users must log in before submitting responses
- **One Response Per User**: Each user can only submit one response per survey
- **Topic Permissions**: Users must have read access to the topic to view surveys
- **Posting Permissions**: Users must have posting permissions in the topic to submit responses
- **Archived Topics**: Surveys in archived topics cannot accept new responses
- **Deleted Posts**: Surveys in deleted posts are no longer accessible

## Limitations

- Only one survey is allowed per post
- After a response, keep existing questions, assigned keys, types and answer choices.
- All survey field questions must be unique within a single survey
- Survey field questions cannot be blank

## Technical Details

### Database Schema
The plugin creates four main database tables:
- `surveys`: Main survey records
- `survey_fields`: Individual fields within surveys
- `survey_field_options`: Options for choice-based fields
- `survey_responses`: User responses to survey fields

### Styling
The plugin includes responsive CSS that adapts to your theme. Custom styling can be added by targeting these CSS classes:
- `.survey` - Main survey container
- `.survey-field` - Individual field wrapper
- `.field-[type]` - Specific field type containers
- `.submit-response` - Submit button

## Feedback and Support

If you have issues or suggestions for the plugin, please bring them up on [Discourse Meta](https://meta.discourse.org).