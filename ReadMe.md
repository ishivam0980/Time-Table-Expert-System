# Intelligent Timetable Generator

<img src="https://img.shields.io/badge/Made%20with-Prolog-blue.svg" alt="Made with Prolog">

A Prolog expert system that loads course, staff, and availability data from CSV files and generates a conflict-free weekly timetable.

This project was built by team think4ce.

## Project Files

- `timetable.pl` - main Prolog program
- `courses.csv` - course list, type, and required hours
- `staff_assignments.csv` - theory, instructor, and demonstrator mapping
- `availability.csv` - lecturer availability by day and time
- `staff.csv` - full name to short code mapping used in the timetable display

## Requirements

- GNU Prolog is recommended
- The CSV files must stay in the same folder as `timetable.pl`

## How to Run

1. Open a terminal in the project folder.

2. Start GNU Prolog:

```prolog
gprolog
```

3. Load the program:

```prolog
| ?- consult('timetable.pl').
```

4. Load the CSV data:

```prolog
| ?- load_data.
```

5. Generate the timetable:

```prolog
| ?- generate_timetable.
```

6. Display the final timetable:

```prolog
| ?- show_timetable.
```

7. Exit Prolog:

```prolog
| ?- halt.
```

## Useful Predicates

- `load_data.` loads all CSV files into memory
- `cleanup.` clears the current `schedule/4` facts
- `generate_timetable.` creates a new schedule
- `show_timetable.` prints the timetable in table form

## Notes

- The scheduler uses backtracking and a most-constrained-first ordering to reduce conflicts.
- Practical subjects require both the instructor and demonstrator to be available.
- If you edit the CSV files, run `cleanup.` before generating a new timetable.

## Example Session

```prolog
| ?- consult('timetable.pl').
| ?- load_data.
| ?- generate_timetable.
| ?- show_timetable.
```

