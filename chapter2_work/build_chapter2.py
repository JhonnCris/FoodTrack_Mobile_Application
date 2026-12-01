from pathlib import Path
from hashlib import sha256
from copy import deepcopy
from datetime import date

from PIL import Image, ImageDraw, ImageFont
from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT, WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, RGBColor

ROOT = Path(__file__).parent
REFERENCE = ROOT / 'reference_template.docx'
OUTPUT = ROOT / 'FoodTrack_Chapter_2.docx'
SCREENSHOTS = ROOT / 'screenshots'
EXPECTED_SHA256 = '541a003ec71f6f0873c11eab1aaad5827e1b9fd66d0c193cfafaa28413b7b534'

GREEN = '239D67'
PALE_GREEN = 'EAF6EF'
GRID = 'D9D9D9'
NAVY = '16324F'


def font(size=10, bold=False):
    for candidate in ('arial.ttf', 'calibri.ttf'):
        try:
            return ImageFont.truetype(candidate, size=size)
        except OSError:
            pass
    return ImageFont.load_default()


def rounded_box(draw, box, text, fill, outline, text_fill='000000', radius=18, size=18):
    draw.rounded_rectangle(box, radius=radius, fill=f'#{fill}', outline=f'#{outline}', width=2)
    f = font(size, True)
    bbox = draw.multiline_textbbox((0, 0), text, font=f, spacing=4, align='center')
    x = (box[0] + box[2] - (bbox[2] - bbox[0])) / 2
    y = (box[1] + box[3] - (bbox[3] - bbox[1])) / 2
    draw.multiline_text((x, y), text, font=f, fill=f'#{text_fill}', spacing=4, align='center')


def arrow(draw, start, end, color=GREEN):
    draw.line((start, end), fill=f'#{color}', width=3)
    x1, y1 = start
    x2, y2 = end
    if abs(x2-x1) >= abs(y2-y1):
        sign = 1 if x2 > x1 else -1
        points = [(x2, y2), (x2 - sign*12, y2-7), (x2-sign*12, y2+7)]
    else:
        sign = 1 if y2 > y1 else -1
        points = [(x2, y2), (x2-7, y2-sign*12), (x2+7, y2-sign*12)]
    draw.polygon(points, fill=f'#{color}')


def make_use_case(path):
    img = Image.new('RGB', (1500, 1320), 'white')
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((430, 55, 1400, 1265), radius=22, outline=f'#{GREEN}', width=4)
    d.text((915, 78), 'FoodTrack Mobile Application', font=font(26, True), fill=f'#{NAVY}', anchor='ma')
    # stick figure
    d.ellipse((130, 550, 195, 615), outline=f'#{NAVY}', width=4)
    d.line((162, 615, 162, 770), fill=f'#{NAVY}', width=4)
    d.line((162, 660, 100, 710), fill=f'#{NAVY}', width=4)
    d.line((162, 660, 225, 710), fill=f'#{NAVY}', width=4)
    d.line((162, 770, 108, 845), fill=f'#{NAVY}', width=4)
    d.line((162, 770, 218, 845), fill=f'#{NAVY}', width=4)
    d.text((162, 880), 'User', font=font(24, True), fill=f'#{NAVY}', anchor='ma')
    cases = [
        ('Create account / sign in', (660, 150, 1170, 270)),
        ('Complete profile and goals', (660, 310, 1170, 430)),
        ('View daily dashboard', (660, 470, 1170, 590)),
        ('Browse or search foods', (660, 630, 1170, 750)),
        ('Log a food to a meal', (660, 790, 1170, 910)),
        ('Review diary and edit entries', (660, 950, 1170, 1070)),
        ('View recommendations', (660, 1110, 1170, 1230)),
    ]
    for label, box in cases:
        rounded_box(d, box, label, 'F7FBF8', GREEN, size=18)
        d.line((245, 700, box[0], (box[1]+box[3])//2), fill=f'#{GREEN}', width=2)
    img.save(path)


def make_framework(path):
    img = Image.new('RGB', (1500, 650), 'white')
    d = ImageDraw.Draw(img)
    groups = [
        ('INPUT', 'Account details\nBody measurements\nGoals and food preferences\nFood and serving selection', (75, 125, 445, 520)),
        ('PROCESS', 'Validate profile data\nEstimate nutrition target\nFilter food choices\nCalculate meal nutrition\nUpdate daily totals', (565, 125, 935, 520)),
        ('OUTPUT', 'Personal daily target\nMeal diary and macro totals\nSuitable food suggestions\nProfile-based recommendations', (1055, 125, 1425, 520)),
    ]
    for title, body, box in groups:
        rounded_box(d, box, title + '\n\n' + body, PALE_GREEN, GREEN, size=21)
    arrow(d, (445, 325), (565, 325))
    arrow(d, (935, 325), (1055, 325))
    d.text((750, 65), 'FoodTrack Conceptual Framework', font=font(30, True), fill=f'#{NAVY}', anchor='ma')
    img.save(path)


def delete_all_body(doc):
    body = doc._element.body
    for child in list(body):
        if child.tag != qn('w:sectPr'):
            body.remove(child)


def set_cell_shading(cell, fill):
    tc_pr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement('w:shd')
    shd.set(qn('w:fill'), fill)
    tc_pr.append(shd)


def set_cell_border(cell, color=GRID):
    tc_pr = cell._tc.get_or_add_tcPr()
    borders = tc_pr.first_child_found_in('w:tcBorders')
    if borders is None:
        borders = OxmlElement('w:tcBorders')
        tc_pr.append(borders)
    for edge in ('top', 'left', 'bottom', 'right'):
        tag = qn(f'w:{edge}')
        el = borders.find(tag)
        if el is None:
            el = OxmlElement(f'w:{edge}')
            borders.append(el)
        el.set(qn('w:val'), 'single')
        el.set(qn('w:sz'), '6')
        el.set(qn('w:color'), color)


def cell_text(cell, text, bold=False, size=9, align=WD_ALIGN_PARAGRAPH.LEFT):
    cell.text = ''
    p = cell.paragraphs[0]
    p.alignment = align
    p.paragraph_format.space_after = Pt(2)
    r = p.add_run(text)
    r.bold = bold
    r.font.name = 'Arial'
    r.font.size = Pt(size)
    cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
    set_cell_border(cell)


def para(doc, text='', bold=False, italic=False, size=11, align=None, after=6, before=0):
    p = doc.add_paragraph(style='normal1')
    if align is not None:
        p.alignment = align
    p.paragraph_format.space_before = Pt(before)
    p.paragraph_format.space_after = Pt(after)
    p.paragraph_format.line_spacing = 1.15
    r = p.add_run(text)
    r.bold = bold
    r.italic = italic
    r.font.name = 'Arial'
    r.font.size = Pt(size)
    r.font.color.rgb = RGBColor(0, 0, 0)
    return p


def heading(doc, text):
    p = doc.add_paragraph(style='Heading 1')
    p.paragraph_format.space_before = Pt(14)
    p.paragraph_format.space_after = Pt(6)
    r = p.add_run(text)
    r.font.name = 'Arial'
    r.font.size = Pt(13)
    r.bold = True
    r.font.color.rgb = RGBColor(0, 0, 0)
    return p


def caption(doc, text):
    return para(doc, text, italic=True, size=9, align=WD_ALIGN_PARAGRAPH.CENTER, after=8)


def screenshot_table(doc, items):
    table = doc.add_table(rows=0, cols=2)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    for i in range(0, len(items), 2):
        row = table.add_row()
        for col, item in enumerate(items[i:i+2]):
            path, label, note = item
            cell = row.cells[col]
            cell.width = Inches(3.15)
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            set_cell_border(cell, 'FFFFFF')
            p = cell.paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER
            p.paragraph_format.space_after = Pt(2)
            p.add_run().add_picture(str(path), width=Inches(1.40))
            p2 = cell.add_paragraph()
            p2.alignment = WD_ALIGN_PARAGRAPH.CENTER
            p2.paragraph_format.space_after = Pt(1)
            run = p2.add_run(label)
            run.bold = True
            run.font.name = 'Arial'
            run.font.size = Pt(8.5)
            p3 = cell.add_paragraph()
            p3.alignment = WD_ALIGN_PARAGRAPH.CENTER
            p3.paragraph_format.space_after = Pt(8)
            r3 = p3.add_run(note)
            r3.italic = True
            r3.font.name = 'Arial'
            r3.font.size = Pt(7.5)
        if len(items[i:i+2]) == 1:
            row.cells[1].text = ''
    doc.add_paragraph().add_run().add_break(WD_BREAK.PAGE)


def diagram(doc, path, caption_text, width=6.1):
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.add_run().add_picture(str(path), width=Inches(width))
    caption(doc, caption_text)


def add_gantt(doc):
    para(doc, 'The project work began on October 29, 2026. The schedule below records the completed design and development period up to November 28, 2026. Activities overlap where later work depended on an earlier working screen or data flow.', size=10)
    headers = ['Activity', 'Oct 29-Nov 1', 'Nov 2-8', 'Nov 9-15', 'Nov 16-22', 'Nov 23-28', 'Dependency']
    rows = [
        ('Requirements and feature planning', [1, 0, 0, 0, 0], 'Project scope'),
        ('User-flow mapping and wireframes', [0, 1, 0, 0, 0], 'Requirements'),
        ('Project setup and authentication', [0, 1, 1, 0, 0], 'Wireframe direction'),
        ('Onboarding and profile preferences', [0, 0, 1, 0, 0], 'Authentication'),
        ('Food database and browse screen', [0, 0, 1, 1, 0], 'Profile data'),
        ('Meal logging and daily dashboard', [0, 0, 0, 1, 0], 'Food data'),
        ('Recommendations and profile refinement', [0, 0, 0, 1, 1], 'Meal and profile flows'),
        ('Testing, corrections, and documentation', [0, 0, 0, 0, 1], 'Implemented features'),
    ]
    table = doc.add_table(rows=1, cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    widths = [1.75, .70, .70, .70, .70, .70, 1.05]
    for c, (h, w) in enumerate(zip(headers, widths)):
        table.columns[c].width = Inches(w)
        set_cell_shading(table.rows[0].cells[c], NAVY)
        cell_text(table.rows[0].cells[c], h, True, 7.5, WD_ALIGN_PARAGRAPH.CENTER)
        for run in table.rows[0].cells[c].paragraphs[0].runs:
            run.font.color.rgb = RGBColor(255, 255, 255)
    for activity, weeks, dep in rows:
        cells = table.add_row().cells
        cell_text(cells[0], activity, size=8)
        for j, active in enumerate(weeks):
            set_cell_shading(cells[j+1], GREEN if active else 'FFFFFF')
            cell_text(cells[j+1], '■' if active else '', size=10, align=WD_ALIGN_PARAGRAPH.CENTER)
            if active:
                for run in cells[j+1].paragraphs[0].runs:
                    run.font.color.rgb = RGBColor(255, 255, 255)
        cell_text(cells[6], dep, size=7.5)
    caption(doc, 'Figure 16. Gantt chart of FoodTrack development activities from October 29 to November 28, 2026.')


def add_test_cases(doc):
    para(doc, 'The following test cases were used as a functional walkthrough of the current FoodTrack prototype. Actual results describe what was observed in the implemented screens shown in this chapter.', size=10)
    headers = ['ID', 'Scenario', 'Steps', 'Expected result', 'Actual result', 'Status']
    cases = [
        ('TC-01', 'Account registration', 'Enter name, email, and password; select Sign up.', 'The form accepts valid details and proceeds to onboarding.', 'The sign-up screen accepts the entered details and moves to the profile steps.', 'Passed'),
        ('TC-02', 'Profile setup', 'Enter age, height, weight, goal, activity, diet, and allergies.', 'The selections are retained for review.', 'The review page shows the chosen profile values before recommendation generation.', 'Passed'),
        ('TC-03', 'Daily target generation', 'Select Generate my recommendations on the review page.', 'A calorie target and macro values are displayed.', 'The review screen displays an estimated daily target and macro breakdown.', 'Passed'),
        ('TC-04', 'Food browsing', 'Open Food; search or select a listed food.', 'Available foods can be browsed by category or list.', 'The food database shows recent, favorite, and popular food entries.', 'Passed'),
        ('TC-05', 'Add food to meal', 'Choose a food, set serving size, select Lunch, then save.', 'The entry is added to the selected meal with nutrition values.', 'The add-to-log screen shows serving nutrition and saves the item to Lunch.', 'Passed'),
        ('TC-06', 'Daily diary update', 'Open Log after saving a meal entry.', 'The entry and daily calorie total appear in the diary.', 'The diary lists the meal item and updates the daily total and progress bar.', 'Passed'),
        ('TC-07', 'Personalized suggestion', 'Open For You after profile completion.', 'A suitable recommendation is shown with an action to add it.', 'A recommended meal card shows calories, protein, a reason, and an Add to log action.', 'Passed'),
    ]
    table = doc.add_table(rows=1, cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    widths = [.45, .85, 1.15, 1.2, 1.45, .5]
    for i, (h, w) in enumerate(zip(headers, widths)):
        table.columns[i].width = Inches(w)
        set_cell_shading(table.rows[0].cells[i], NAVY)
        cell_text(table.rows[0].cells[i], h, True, 7.2, WD_ALIGN_PARAGRAPH.CENTER)
        for r in table.rows[0].cells[i].paragraphs[0].runs:
            r.font.color.rgb = RGBColor(255, 255, 255)
    for values in cases:
        cells = table.add_row().cells
        for i, value in enumerate(values):
            cell_text(cells[i], value, size=7.1, align=WD_ALIGN_PARAGRAPH.CENTER if i in (0, 5) else WD_ALIGN_PARAGRAPH.LEFT)
    caption(doc, 'Table 1. FoodTrack functional test cases and observed results.')


def build():
    actual_hash = sha256(REFERENCE.read_bytes()).hexdigest()
    if actual_hash != EXPECTED_SHA256:
        raise RuntimeError('The reference template changed after distillation.')
    make_use_case(ROOT / 'use_case.png')
    make_framework(ROOT / 'conceptual_framework.png')
    doc = Document(REFERENCE)
    delete_all_body(doc)
    normal = doc.styles['normal1']
    normal.font.name = 'Arial'
    normal.font.size = Pt(11)
    normal.font.color.rgb = RGBColor(0, 0, 0)

    heading(doc, 'Chapter 2:')
    para(doc, 'Conceptualizing the FoodTrack Mobile Application', bold=True, size=12, after=12)
    para(doc, 'This chapter presents the proposed FoodTrack mobile application as a practical nutrition companion for users who want to understand their daily food intake. The design turns a short onboarding process into a personal calorie target, then gives the user a simple way to browse foods, record meals, review the day, and receive suggestions that fit the profile they created.', size=10)

    heading(doc, 'VI. Wireframes')
    para(doc, 'The wireframes show the main flow of the application from account creation to meal logging. Each screen keeps the next action visible and uses the same green accent to distinguish selected choices, progress, and primary buttons. The sequence is deliberately short so that users can enter their nutrition details once and then focus on their daily meal record.', size=10)
    screenshots = [
        ('Screenshot 2026-11-27 232332.png', 'Figure 1. Account registration', 'The page contains text fields for the full name, email address, and password, with a visible Sign up button as the main action. The progress bar tells users that registration is the first of seven onboarding steps, while the Log in link gives returning users a direct way to enter an existing account.'),
        ('Screenshot 2026-11-28 000035.png', 'Figure 2. Starting information', 'This screen asks for age, height, and current weight. Unit controls beside height and weight allow the user to work in the unit that is familiar to them. Selecting Next saves these details for the calorie estimate, while Back lets the user correct an earlier entry.'),
        ('Screenshot 2026-11-28 000045.png', 'Figure 3. Goal selection', 'The page presents goals as separate selectable cards, including muscle development, weight management, weight gain, balanced diet, and improved nutrient intake. A highlighted card and radio indicator make the current choice easy to recognize. After choosing a direction, the user selects Next to continue with a plan that reflects that goal.'),
        ('Screenshot 2026-11-28 000106.png', 'Figure 4. Activity level', 'The activity screen lists four plain-language options, from sedentary to very active, with a short exercise description under each one. The user taps the card that best describes a typical week. FoodTrack uses the selected activity level together with the body details and goal when estimating the daily nutrition target.'),
        ('Screenshot 2026-11-28 000114.png', 'Figure 5. Food preferences', 'Dietary preferences are displayed as quick-select chips, and allergy choices are grouped below them so they are not missed. Users can select more than one allergen when needed. The selected information helps FoodTrack prioritize suitable food choices and warn the user about foods that may conflict with the stated preferences.'),
        ('Screenshot 2026-11-28 000122.png', 'Figure 6. Plan details', 'This optional screen allows the user to add disliked foods, name a preferred cuisine, and set a weekly food budget using a slider. These details are not required to create an account, which keeps onboarding flexible. Users may choose Skip or select Next after providing the preferences they want FoodTrack to consider.'),
        ('Screenshot 2026-11-28 000204.png', 'Figure 7. Plan review', 'The review page gathers the entered profile, goal, activity level, diet, and preferences in one editable summary. Each section has an Edit action so the user can return to the relevant onboarding step without restarting the process. The estimated calorie target and macro values appear below the summary before the user selects Generate my recommendations.'),
        ('Screenshot 2026-11-28 000214.png', 'Figure 8. Home dashboard', 'The dashboard is the user’s daily starting point. A calorie card shows consumed calories, calories remaining, and the current goal, while the macro card breaks progress into protein, carbohydrates, and fats. The meal list provides a quick view of breakfast, lunch, and dinner, and the plus buttons allow the user to add food directly to a specific meal.'),
        ('Screenshot 2026-11-28 000222.png', 'Figure 9. Food database', 'The food database combines a search bar, category filters, recent foods, favorites, and popular choices in one browsing screen. A user can search for a food name or narrow the list with a category chip before selecting an item. The heart control supports saving items as favorites for faster access in later meal entries.'),
        ('Screenshot 2026-11-28 000231.png', 'Figure 10. Daily log', 'The diary organizes recorded foods under Breakfast, Lunch, Dinner, and Snacks so the day is easy to review at a glance. Each entry shows its food name and calorie value, with edit and delete icons for corrections. The daily total and progress bar at the bottom give immediate feedback on how the user’s intake compares with the target.'),
        ('Screenshot 2026-11-28 000303.png', 'Figure 11. For You', 'The recommendation screen presents a meal suggestion chosen to fit the user’s stated goal and preferences. The card includes an image, calorie value, protein amount, ingredients, and a short explanation of why the item is appropriate. Users can open View details for more information or choose Add to log to record the suggested meal immediately.'),
        ('Screenshot 2026-11-28 000312.png', 'Figure 12. Profile', 'The profile screen collects the settings that influence FoodTrack’s guidance, including personal information, fitness goal, dietary preferences, disliked foods, and budget. Each row has a forward arrow so the user can revise one area without affecting unrelated settings. The lower options support recommendation refresh and account or privacy management.'),
        ('Screenshot 2026-11-28 000503.png', 'Figure 13. Add to log', 'This confirmation page appears after the user selects a food from the database or a recommendation. Plus and minus controls change the serving quantity, while the meal buttons determine where the entry will appear in the diary. The nutrition preview updates before the user presses Save to Lunch, giving the user a final check of calories and macronutrients.'),
    ]
    items = [(SCREENSHOTS / file, label, note) for file, label, note in screenshots]
    for start in range(0, len(items), 4):
        screenshot_table(doc, items[start:start+4])

    heading(doc, 'VII. Task Analysis')
    para(doc, 'The main transaction in FoodTrack is recording a selected food in a meal. This task begins at the dashboard because the user can see today’s remaining calories before deciding what to add.', size=10)
    task_steps = [
        ('1. Access the dashboard', 'The user opens FoodTrack and checks the calorie card, macro progress, and meal summary.'),
        ('2. Open the food database', 'The user selects Food from the bottom navigation, then scans recent foods, favorites, popular choices, or search results.'),
        ('3. Choose a food item', 'The user selects a food such as grilled chicken breast and opens the add-to-log screen.'),
        ('4. Set quantity and meal', 'The user adjusts the number of servings, checks the serving unit, and selects Breakfast, Lunch, Dinner, or Snacks.'),
        ('5. Review nutrition preview', 'The application recalculates calories, protein, carbohydrates, and fat for the selected quantity.'),
        ('6. Save the entry', 'The user selects Save to Lunch or the relevant meal button. The entry is stored in the daily diary.'),
        ('7. Confirm the updated day', 'The user returns to the dashboard or log to see the meal entry and updated daily progress.'),
    ]
    table = doc.add_table(rows=1, cols=2)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    for i, header in enumerate(['User action', 'FoodTrack response']):
        set_cell_shading(table.rows[0].cells[i], NAVY)
        cell_text(table.rows[0].cells[i], header, True, 9, WD_ALIGN_PARAGRAPH.CENTER)
        for r in table.rows[0].cells[i].paragraphs[0].runs:
            r.font.color.rgb = RGBColor(255, 255, 255)
    for action, response in task_steps:
        cells = table.add_row().cells
        cell_text(cells[0], action, True, 9)
        cell_text(cells[1], response, size=9)
    caption(doc, 'Table 2. Task analysis for the main food-logging transaction.')

    heading(doc, 'VIII. Use Case')
    para(doc, 'The primary actor is the FoodTrack user. The use case diagram focuses on actions the user performs directly in the app and the system functions that support a daily nutrition record.', size=10)
    diagram(doc, ROOT / 'use_case.png', 'Figure 14. Use case diagram for the FoodTrack mobile application.')
    para(doc, 'Main flow: A user creates an account or signs in, completes the profile questions, and receives an estimated daily target. From the dashboard, the user browses the food database, selects a food, sets the serving and meal type, and saves it. FoodTrack updates the diary and daily nutrition totals. The user can then review recommendations or revise profile preferences when needed.', size=10)

    heading(doc, 'IX. Conceptual Framework')
    para(doc, 'FoodTrack follows an input-process-output framework. Personal details and food choices are the inputs. The system uses them to estimate a daily target, screen food choices against preferences, calculate the nutrition of recorded servings, and update the daily record. The resulting outputs are designed to help the user see what has been eaten and decide what to eat next.', size=10)
    diagram(doc, ROOT / 'conceptual_framework.png', 'Figure 15. Input-process-output conceptual framework of FoodTrack.')

    heading(doc, 'X. Gantt Chart')
    add_gantt(doc)

    heading(doc, 'XI. Test Case')
    add_test_cases(doc)

    doc.save(OUTPUT)
    print(OUTPUT)


if __name__ == '__main__':
    build()
