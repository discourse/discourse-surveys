# Discourse Surveys

A comprehensive Discourse plugin for creating interactive surveys with multiple field types. This plugin allows you to embed surveys directly into your posts and collect structured responses from your community members.

## Features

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

### Basic Survey Structure

All surveys must be wrapped in `[survey]` tags:

```markdown
[survey name="my-survey" title="Customer Feedback Survey"]
<!-- Survey fields go here -->
[/survey]
```

### Survey Attributes

- `name`: Unique identifier for the survey (defaults to "survey")
- `title`: Optional title displayed at the top of the survey
- `public`: Set visibility (future feature)
- `status`: Survey status (future feature)

### Field Types

#### 1. Radio Buttons (Single Choice)

```markdown
[radio question="What is your favorite color?"]
- Red
- Blue
- Green
- Yellow
[/radio]
```

#### 2. Checkboxes (Multiple Choice)

```markdown
[checkbox question="Which features do you use? (Select all that apply)"]
- Email notifications
- Mobile app
- Desktop notifications
- API access
[/checkbox]
```

#### 3. Dropdown Selection

```markdown
[dropdown question="What is your age group?"]
- Under 18
- 18-24
- 25-34
- 35-44
- 45-54
- 55+
[/dropdown]
```

#### 4. Text Area (Long Form Text)

```markdown
[textarea question="Please provide detailed feedback:" required="false"]
[/textarea]
```

#### 5. Number Selection

```markdown
[number question="Rate this feature from 1-10:" min="1" max="10"]
[/number]
```

Number fields default to 1 through 10. A range with more than 100 choices displays a whole-number input. Both bounds are inclusive.

```markdown
[number min="0" max="10000" question="How many licenses do you have?"]
[/number]
```

#### 6. Star Rating

```markdown
[star question="How would you rate your overall experience?"]
[/star]
```

#### 7. Thumbs Up/Down

```markdown
[thumbs question="Would you recommend this to others?"]
[/thumbs]
```

### Field Attributes

All field types support these attributes:

- `question`: The question text (required)
- `required`: Whether the field must be filled (`true`/`false`, defaults to `true`)
- `class`: Custom CSS class applied to the field wrapper
- `min`: Minimum value for number fields
- `max`: Maximum value for number fields

### Edit a survey in the original post

Keep each question's key when editing its wording. Keys are unique within a survey and case-sensitive. Start with a letter and use up to 64 ASCII letters, digits, underscores or hyphens.

For existing surveys, add keys while keeping the wording unchanged, then save before editing the wording. You can also correct one unkeyed question at a time in its original position. Only reword a question if the old answers still mean the same thing. Adding questions leaves those columns blank for previous respondents.

### Complete Example

```markdown
[survey name="product-feedback" title="Product Feedback Survey"]

[radio question="How did you hear about us?"]
- Search engine
- Social media
- Friend recommendation
- Advertisement
- Other
[/radio]

[checkbox question="Which features are most important to you?"]
- Speed
- Security
- User interface
- Customer support
- Price
[/checkbox]

[dropdown question="How often do you use our product?"]
- Daily
- Weekly
- Monthly
- Rarely
[/dropdown]

[star question="Overall satisfaction rating:"]
[/star]

[number question="How likely are you to recommend us? (1-10)"]
[/number]

[textarea question="Any additional comments?" required="false"]
[/textarea]

[thumbs question="Would you purchase again?"]
[/thumbs]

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
[survey name="styled-survey"]

[textarea question="Your name:" class="small-textarea"]
[/textarea]

[textarea question="Detailed feedback:" class="large-textarea"]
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
[radio question="Pick one:" class="highlighted-field"]
- Option A
- Option B
[/radio]
```

### Mixed Required and Optional Fields

```markdown
[survey name="mixed-survey"]

[radio question="What is your role?" required="true"]
- Developer
- Designer
- Manager
- Other
[/radio]

[textarea question="Any additional thoughts?" required="false"]
[/textarea]

[/survey]
```

## User Experience

### For Survey Creators
1. Write your survey using the markdown syntax above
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

## Trigger Discourse Workflows

With Discourse Workflows enabled, add the **Survey submitted** trigger to a workflow. Optionally select a specific survey or scope the trigger with category, tag, or topic filters.

When a respondent submits a survey, the trigger runs after the response commits and outputs:

- `survey_id`, `survey_name`, `survey_title`, `post_id`, and `topic_id`
- `topic`, `user`, and `actor`
- `answers`: an object keyed by each question's `key` (for example, `{{ $json.answers.satisfaction }}`)
  - `star` and `number`: integer (or `null` when unanswered or out of range for star ratings)
  - `radio`, `dropdown`, and `textarea`: string (or `null` when unanswered)
  - `thumbs`: `"up"`, `"down"`, or `null`
  - `checkbox`: array of selected option labels

Connect built-in Workflows nodes such as **If** to branch on any answer (for example, `{{ $json.answers.satisfaction }}` equals `Dissatisfied`, or `{{ $json.answers.overall }}` is at most `2`) and **Send personal message** to notify staff with the submitted answers.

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