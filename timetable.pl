
% --- Dynamic predicates ---
:- dynamic(course/3).             % course(CourseID, FullName, Type)
:- dynamic(required_hours/2).     % required_hours(CourseID, HoursPerWeek)
:- dynamic(teaches/2).            % teaches(Lecturer, CourseID) - For Theory subjects
:- dynamic(instuctor/2).          % instuctor(Lecturer, CourseID) - Main Lab Teacher
:- dynamic(demonstrator/2).       % demonstrator(Lecturer, CourseID) - Assistant Lab Teacher
:- dynamic(lecturer_available/3). % lecturer_available(Lecturer, Day, TimeSlot)
:- dynamic(staff_code/2).         % staff_code(FullName, ShortCode) - Mapping for display
:- dynamic(schedule/4).           % schedule(CourseID, Teacher, Day, Time) - Final Output


% =================================================================
% CSV READER
% =================================================================

% --- GNU Prolog compatibility ---
% pairs_values/2 not built-in in GNU Prolog
pairs_values([], []).
pairs_values([_-V|Rest], [V|Vs]) :-
    pairs_values(Rest, Vs).

% atom_number/2 not built-in in GNU Prolog
atom_to_number(Atom, Number) :-
    atom_codes(Atom, Codes),
    number_codes(Number, Codes).


% Read one line from a stream as a char list.
% Returns end_of_file atom when stream ends.
read_line(Stream, Result) :-
    get_char(Stream, C),
    ( C == end_of_file -> Result = end_of_file
    ; C == '\n'        -> Result = []
    ;                     read_line_rest(Stream, C, Result)
    ).

read_line_rest(Stream, Char, [Char|Rest]) :-
    get_char(Stream, Next),
    ( Next == end_of_file -> Rest = []
    ; Next == '\n'        -> Rest = []
    ;                        read_line_rest(Stream, Next, Rest)
    ).

% Split a char list on commas -> list of char lists
split_comma([], [[]]) :- !.
split_comma([','|Rest], [[]|Fields]) :- !,
    split_comma(Rest, Fields).
split_comma([C|Rest], [[C|Field]|Fields]) :-
    split_comma(Rest, [Field|Fields]).

% Convert char list to atom
chars_to_atom(Chars, Atom) :- atom_chars(Atom, Chars).

% Parse one raw line into a list of field atoms
parse_row(LineChars, Fields) :-
    split_comma(LineChars, FieldCharLists),
    maplist(chars_to_atom, FieldCharLists, Fields).

% Read all non-empty rows from an open stream
read_all_rows(Stream, Rows) :-
    read_line(Stream, Line),
    ( Line == end_of_file ->
        Rows = []
    ; Line == [] ->
        read_all_rows(Stream, Rows)
    ;
        parse_row(Line, Row),
        read_all_rows(Stream, Rest),
        Rows = [Row|Rest]
    ).







% =================================================================
% DATA LOADERS (one per CSV file)
% =================================================================

% courses.csv: course_id, name, type, hours
load_courses(File) :-
    open(File, read, Stream),
    read_all_rows(Stream, Rows),
    close(Stream),
    forall(
        member([Id, Name, Type, HAtom], Rows),
        ( atom_to_number(HAtom, H),
          assertz(course(Id, Name, Type)),
          assertz(required_hours(Id, H))
        )
    ).

% staff_assignments.csv: role, person, course
load_staff(File) :-
    open(File, read, Stream),
    read_all_rows(Stream, Rows),
    close(Stream),
    forall(
        member([Role, Person, Course], Rows),
        assert_staff_role(Role, Person, Course)
    ).

assert_staff_role(teaches,      P, C) :- assertz(teaches(P, C)).
assert_staff_role(instructor,   P, C) :- assertz(instuctor(P, C)).
assert_staff_role(demonstrator, P, C) :- assertz(demonstrator(P, C)).

% availability.csv: person, day, timeslot
load_availability(File) :-
    open(File, read, Stream),
    read_all_rows(Stream, Rows),
    close(Stream),
    forall(
        member([Person, Day, TAtom], Rows),
        ( atom_to_number(TAtom, T),
          assertz(lecturer_available(Person, Day, T))
        )
    ).

% staff.csv: full_name, short_code
load_staff_codes(File) :-
    open(File, read, Stream),
    read_all_rows(Stream, Rows),
    close(Stream),
    forall(
        member([Full, Short], Rows),
        assertz(staff_code(Full, Short))
    ).

% Master loader - call this FIRST before anything else
load_data :-
    load_courses('courses.csv'),
    load_staff('staff_assignments.csv'),
    load_availability('availability.csv'),
    load_staff_codes('staff.csv'),
    write('All CSV data loaded successfully.'), nl.


% =================================================================
% TIME SLOTS
% =================================================================

time_slot(Day, Time) :-
    member(Day,  [monday, tuesday, wednesday, thursday, friday]),
    member(Time, [830, 930, 1030, 1130, 1330, 1430, 1530]).


% =================================================================
% CONSTRAINT RULES
% =================================================================

% Theory: any assigned lecturer must be available
available_slot(Course, L, D, T) :-
    course(Course, _, theory),
    teaches(L, Course),
    lecturer_available(L, D, T).

% Practical: instructor AND demonstrator must both be free
% We track the Instructor (I) as the primary teacher for the schedule
available_slot(Course, I, D, T) :-
    course(Course, _, practical),
    instuctor(I, Course),
    demonstrator(Demo, Course),
    lecturer_available(I, D, T),
    lecturer_available(Demo, D, T).


% =================================================================
% SCHEDULING ENGINE (with Backtracking)
% =================================================================

% Check if a time slot is already used in the current schedule
slot_taken(D, T, Schedule) :-
    member(slot(_, _, D, T), Schedule).

% Try to assign H slots for course C from available slots.
% No cut (!) here — Prolog can backtrack and try different combinations.
%
% Base case: all hours assigned, nothing more to do
assign_slots_bt(_, 0, _, Schedule, Schedule).
% Option 1: This slot is FREE — take it and continue
assign_slots_bt(C, H, [(D,T,L)|Rest], CurrSchedule, FinalSchedule) :-
    H > 0,
    \+ slot_taken(D, T, CurrSchedule),
    H1 is H - 1,
    assign_slots_bt(C, H1, Rest, [slot(C,L,D,T)|CurrSchedule], FinalSchedule).
% Option 2: Skip this slot (maybe its taken, or maybe skipping leads to a better solution)
assign_slots_bt(C, H, [_|Rest], CurrSchedule, FinalSchedule) :-
    H > 0,
    assign_slots_bt(C, H, Rest, CurrSchedule, FinalSchedule).

% Schedule ALL courses one by one, passing the growing schedule list forward
schedule_all([], Schedule, Schedule).
schedule_all([C|RestCourses], CurrSchedule, FinalSchedule) :-
    required_hours(C, H),
    findall((D,T,L), available_slot(C,L,D,T), Slots),
    sort(Slots, SUnique),
    assign_slots_bt(C, H, SUnique, CurrSchedule, AfterCourse),
    schedule_all(RestCourses, AfterCourse, FinalSchedule).

% After a valid complete schedule is found, store it in the database
store_schedule([]).
store_schedule([slot(C, L, D, T)|Rest]) :-
    assertz(schedule(C, L, D, T)),
    store_schedule(Rest).

% Count available slots per course (for MRV heuristic)
course_constraint(C, LCount) :-
    course(C, _, _),
    findall((D,T), available_slot(C,_,D,T), Slots),
    sort(Slots, SUnique),
    length(SUnique, LCount).

% Sort courses: most constrained (fewest options) first
get_scheduled_order(SortedCourses) :-
    findall(N-C, course_constraint(C, N), Pairs),
    keysort(Pairs, Sorted),
    pairs_values(Sorted, SortedCourses).

% Clear previous schedule
cleanup :- retractall(schedule(_,_,_,_)).

% Main entry point
generate_timetable :-
    cleanup,
    get_scheduled_order(Courses),
    schedule_all(Courses, [], FinalSchedule),
    store_schedule(FinalSchedule).


% =================================================================
% DISPLAY
% =================================================================

% Pad a number to fixed width using spaces
write_padded_num(N, Width) :-
    number_codes(N, Codes),
    length(Codes, Len),
    write(N),
    Pad is Width - Len,
    write_spaces(Pad).

% Pad an atom to fixed width using spaces
write_padded_atom(A, Width) :-
    write(A),
    atom_length(A, Len),
    Pad is Width - Len,
    write_spaces(Pad).

% Write N spaces
write_spaces(N) :- N =< 0, !.
write_spaces(N) :-
    put_char(' '),
    N1 is N - 1,
    write_spaces(N1).

% Convert integer timeslot to H:MM AM/PM and write it (padded to 10 chars)
write_time_col(T) :-
    H24 is T // 100,
    ( H24 >= 12 -> AMPM = 'PM' ; AMPM = 'AM' ),
    ( H24 > 12  -> H12 is H24 - 12 ; H12 = H24 ),
    write(H12), write(':30 '), write(AMPM),
    ( H12 >= 10 -> write('  ') ; write('   ') ),
    write('|  ').

% Display one row of the timetable
show_row(T, Days) :-
    write_time_col(T),
    forall(member(D, Days),
        ( (schedule(C, L, D, T), !,
           staff_code(L, Code),
           atom_concat(C, '-', Temp),
           atom_concat(Temp, Code, Display),
           write_padded_atom(Display, 14))
        ; write_padded_atom('-', 14)
        )
    ),
    nl.

% Main display predicate
show_timetable :-
    Times = [830, 930, 1030, 1130, 1330, 1430, 1530],
    Days  = [monday, tuesday, wednesday, thursday, friday],
    nl,
    write('======================================================================='), nl,
    write('                  W E E K L Y   T I M E T A B L E'), nl,
    write('======================================================================='), nl,
    write('TIME        |  MON           TUE           WED           THU           FRI'), nl,
    write('------------+----------------------------------------------------------'), nl,
    forall(member(T, Times), show_row(T, Days)),
    write('------------+----------------------------------------------------------'), nl,
    show_legend.

% Display Legend (Abbreviations index)
show_legend :-
    nl, write('--- SUBJECT LEGEND -----------------------------------------------------------'), nl,
    forall(course(Id, Name, Type), 
           ( write_padded_atom(Id, 10), write(': '), write(Name),
             ( Type == practical -> 
               ( instuctor(I, Id), demonstrator(D, Id), 
                 staff_code(I, IC), staff_code(D, DC),
                 format(' [Lab Team: ~w & ~w]', [IC, DC]) )
             ; true ),
             nl
           )),
    nl, write('--- TEACHER LEGEND -----------------------------------------------------------'), nl,
    forall(staff_code(Full, Short), (write_padded_atom(Short, 10), write(': '), write(Full), nl)),
    nl.


