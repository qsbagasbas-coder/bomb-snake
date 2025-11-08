.model small
.stack 100h

.data
; Constants
LEFT equ 1
TOP equ 1
ROWS equ 20
COLS equ 40
RIGHT equ LEFT + COLS
BOTTOM equ TOP + ROWS

; Messages
msg db "Snake Game with Bombs!",0
instructions db "Use WASD to move, Q to quit",0
gameovermsg db "Game Over! Snake died!",0
bombmsg db "BOOM! You hit a bomb!",0
scoremsg db "Score: ",0
quitmsg db "Thanks for playing!",0

; Game variables
head db '>'                    ; Head character showing direction
head_x db 20                   ; Head X position
head_y db 10                   ; Head Y position
body db 100 dup(0)             ; Array for body segments (row,col pairs)
body_length db 1               ; Current body length
fruit_x db 0                   ; Fruit X position
fruit_y db 0                   ; Fruit Y position
bomb_x db 0                    ; Bomb X position
bomb_y db 0                    ; Bomb Y position
fruit_active db 0              ; Is fruit visible?
bomb_active db 0               ; Is bomb visible?
game_over db 0                 ; Game over flag
quit_flag db 0                 ; Quit game flag
score dw 0                     ; Player score
last_head_x db 20              ; Previous head X position
last_head_y db 10              ; Previous head Y position
random_seed dw 1234            ; Seed for random number generation
just_grew db 0                 ; Flag for when snake grows

.code
main proc far
    mov ax,@data
    mov ds,ax
    mov es,ax

    ; Set video mode to 80x25 text mode
    mov ax,0003h
    int 10h

    ; Show instructions
    call show_instructions

    ; Draw initial game state
    call draw_border
    call generate_items
    call draw_snake
    call draw_items
    call show_score

; Main game loop
game_loop:
    call check_input           ; Check for player input
    cmp quit_flag,1            ; Check if player wants to quit
    je exit_game
    cmp game_over,1            ; Check if game is over
    je game_ended

    call move_snake            ; Move the snake
    call check_collisions      ; Check for collisions
    cmp game_over,1            ; Check if collision caused game over
    je game_ended

    call update_display        ; Update the screen
    call slow_delay            ; Delay for game speed
    jmp game_loop              ; Repeat loop

game_ended:
    call show_game_over        ; Show game over screen

exit_game:
    mov ax,4c00h               ; Exit to DOS
    int 21h
main endp

;----------------------------------------
; PROCEDURE: show_instructions
; Displays game title and instructions, waits for key press
;----------------------------------------
show_instructions proc
    mov dx,0101h               ; Set cursor position (row 1, col 1)
    call set_cursor
    lea bx,msg                 ; Load address of message
    call write_string          ; Display message
    
    mov dx,0301h               ; Set cursor position (row 3, col 1)
    call set_cursor
    lea bx,instructions        ; Load address of instructions
    call write_string          ; Display instructions
    
    mov ah,07h                 ; Wait for key press
    int 21h
    
    mov ax,0003h               ; Clear screen
    int 10h
    ret
show_instructions endp

;----------------------------------------
; PROCEDURE: draw_border
; Draws the game border using '#' characters
;----------------------------------------
draw_border proc
    mov bl,'#'                 ; Border character
    
    ; Draw top border
    mov dh,TOP                 ; Top row
    mov dl,LEFT                ; Left column
    mov cx,COLS                ; Number of columns
top_loop:
    call write_char            ; Write border character
    inc dl                     ; Move to next column
    loop top_loop
    
    ; Draw bottom border
    mov dh,BOTTOM              ; Bottom row
    mov dl,LEFT                ; Left column
    mov cx,COLS                ; Number of columns
bottom_loop:
    call write_char
    inc dl
    loop bottom_loop
    
    ; Draw left border
    mov dh,TOP                 ; Top row
    mov dl,LEFT                ; Left column
    mov cx,ROWS                ; Number of rows
left_loop:
    call write_char
    inc dh                     ; Move to next row
    loop left_loop
    
    ; Draw right border
    mov dh,TOP                 ; Top row
    mov dl,RIGHT               ; Right column
    mov cx,ROWS                ; Number of rows
right_loop:
    call write_char
    inc dh
    loop right_loop
    ret
draw_border endp

;----------------------------------------
; PROCEDURE: draw_snake
; Draws the snake head and body segments on screen
;----------------------------------------
draw_snake proc
    ; Draw head
    mov bl,head                ; Head character based on direction
    mov dh,head_y              ; Head Y position
    mov dl,head_x              ; Head X position
    call write_char            ; Display head
    
    ; Draw body segments
    mov cl,body_length         ; Get body length
    dec cl                     ; Don't count head
    jz no_body                 ; Skip if no body segments
    lea si,body                ; Load address of body array
    mov bl,'o'                 ; Body segment character
draw_body_loop:
    mov dh,[si]                ; Get segment Y position
    mov dl,[si+1]              ; Get segment X position
    call write_char            ; Display body segment
    add si,2                   ; Move to next segment (2 bytes per segment)
    loop draw_body_loop
no_body:
    ret
draw_snake endp

;----------------------------------------
; PROCEDURE: better_random
; Generates a pseudo-random number using linear congruential method
; Output: AX = random number
;----------------------------------------
better_random proc
    mov ax,[random_seed]       ; Load current seed
    mov bx,25173               ; Multiplier
    mul bx                     ; Multiply seed by multiplier
    add ax,13849               ; Add increment
    mov [random_seed],ax       ; Store new seed
    ret
better_random endp

;----------------------------------------
; PROCEDURE: generate_items
; Generates random positions for fruit and bomb
; Ensures items don't overlap with snake head or each other
;----------------------------------------
generate_items proc
    ; Generate fruit position
fruit_gen:
    call better_random         ; Get random number
    and ax,00111111b           ; Limit range for X coordinate
    mov bx,COLS-2              ; Maximum X position (within borders)
    xor dx,dx
    div bx                     ; Divide random number by range
    add dl,LEFT+1              ; Add offset to stay inside border
    mov fruit_x,dl             ; Store fruit X position
    
    call better_random
    and ax,00011111b           ; Limit range for Y coordinate
    mov bx,ROWS-2              ; Maximum Y position
    xor dx,dx
    div bx
    add dl,TOP+1               ; Add offset to stay inside border
    mov fruit_y,dl             ; Store fruit Y position
    
    ; Check if fruit overlaps with snake head
    mov al,fruit_x
    cmp al,head_x
    jne bomb_gen               ; No overlap, continue to bomb generation
    mov al,fruit_y
    cmp al,head_y
    je fruit_gen               ; Overlap detected, regenerate fruit
    
bomb_gen:
    ; Generate bomb position
    call better_random
    and ax,00111111b
    mov bx,COLS-2
    xor dx,dx
    div bx
    add dl,LEFT+1
    mov bomb_x,dl              ; Store bomb X position
    
    call better_random
    and ax,00011111b
    mov bx,ROWS-2
    xor dx,dx
    div bx
    add dl,TOP+1
    mov bomb_y,dl              ; Store bomb Y position
    
    ; Check if bomb overlaps with snake head or fruit
    mov al,bomb_x
    cmp al,head_x
    jne check_fruit_overlap
    mov al,bomb_y
    cmp al,head_y
    je bomb_gen                ; Overlap with head, regenerate bomb
    
check_fruit_overlap:
    mov al,bomb_x
    cmp al,fruit_x
    jne items_ok
    mov al,bomb_y
    cmp al,fruit_y
    je bomb_gen                ; Overlap with fruit, regenerate bomb
    
items_ok:
    mov fruit_active,1         ; Activate fruit
    mov bomb_active,1          ; Activate bomb
    ret
generate_items endp

;----------------------------------------
; PROCEDURE: draw_items
; Draws fruit and bomb on screen if they are active
;----------------------------------------
draw_items proc
    ; Draw fruit if active
    cmp fruit_active,1
    jne no_fruit
    mov bl,'F'                 ; Fruit character
    mov dh,fruit_y             ; Fruit Y position
    mov dl,fruit_x             ; Fruit X position
    call write_char            ; Display fruit
no_fruit:
    
    ; Draw bomb if active
    cmp bomb_active,1
    jne no_bomb
    mov bl,'B'                 ; Bomb character
    mov dh,bomb_y              ; Bomb Y position
    mov dl,bomb_x              ; Bomb X position
    call write_char            ; Display bomb
no_bomb:
    ret
draw_items endp

;----------------------------------------
; PROCEDURE: check_input
; Checks for keyboard input and updates snake direction
; Sets quit_flag if 'Q' key is pressed
;----------------------------------------
check_input proc
    mov ah,01h                 ; Check if key is available
    int 16h
    jz skip_input              ; No key available, skip
    
    mov ah,00h                 ; Get key from buffer
    int 16h
    
    ; Check for quit keys
    cmp al,'q'
    je quit_game
    cmp al,'Q'
    je quit_game
    
    ; Check movement keys
    cmp al,'a'
    je left_key
    cmp al,'A'
    je left_key
    cmp al,'d'
    je right_key
    cmp al,'D'
    je right_key
    cmp al,'w'
    je up_key
    cmp al,'W'
    je up_key
    cmp al,'s'
    je down_key
    cmp al,'S'
    je down_key
    jmp skip_input

left_key:
    cmp head,'>'               ; Prevent 180-degree turn
    je skip_input
    mov head,'<'               ; Set direction to left
    jmp skip_input

right_key:
    cmp head,'<'               ; Prevent 180-degree turn
    je skip_input
    mov head,'>'               ; Set direction to right
    jmp skip_input

up_key:
    cmp head,'v'               ; Prevent 180-degree turn
    je skip_input
    mov head,'^'               ; Set direction to up
    jmp skip_input

down_key:
    cmp head,'^'               ; Prevent 180-degree turn
    je skip_input
    mov head,'v'               ; Set direction to down
    jmp skip_input

quit_game:
    mov quit_flag,1            ; Set quit flag

skip_input:
    ret
check_input endp

;----------------------------------------
; PROCEDURE: move_snake
; Moves snake head based on current direction
; Updates body segments if snake has body
;----------------------------------------
move_snake proc
    ; Save current head position for body movement
    mov al,head_x
    mov [last_head_x],al
    mov al,head_y
    mov [last_head_y],al
    
    ; Move body segments first
    mov al,body_length
    cmp al,1
    jle move_head              ; Skip if snake has no body
    call move_body             ; Move all body segments
    
move_head:
    ; Move head based on current direction
    cmp head,'<'
    je move_left
    cmp head,'>'
    je move_right
    cmp head,'^'
    je move_up
    cmp head,'v'
    je move_down
    ret

move_left:
    dec head_x                 ; Move left
    ret

move_right:
    inc head_x                 ; Move right
    ret

move_up:
    dec head_y                 ; Move up
    ret

move_down:
    inc head_y                 ; Move down
    ret
move_snake endp

;----------------------------------------
; PROCEDURE: move_body
; Shifts all body segments forward
; Adds new segment at old head position
;----------------------------------------
move_body proc
    ; Calculate number of segments to move (excluding head)
    mov cl,body_length
    dec cl
    mov ch,0
    mov ax,cx
    shl ax,1                   ; Multiply by 2 (each segment = 2 bytes)
    lea si,body                ; Start of body array
    add si,ax                  ; Point to last segment
    
; Shift all segments forward in the array
shift_loop:
    mov dl,[si-2]              ; Get previous segment's X
    mov dh,[si-1]              ; Get previous segment's Y
    mov [si],dl                ; Move X to current position
    mov [si+1],dh              ; Move Y to current position
    sub si,2                   ; Move to previous segment
    loop shift_loop
    
    ; Add new segment at old head position
    mov al,[last_head_x]
    mov [body],al              ; First body segment X
    mov al,[last_head_y]
    mov [body+1],al            ; First body segment Y
    ret
move_body endp

;----------------------------------------
; PROCEDURE: clear_position
; Clears a character at specified screen position
; Input: DH = row, DL = column
;----------------------------------------
clear_position proc
    push ax
    push bx
    push cx
    push dx
    mov ah,02h                 ; Set cursor position
    mov bh,0                   ; Page 0
    int 10h
    mov ah,0ah                 ; Write character
    mov al,' '                 ; Space character to clear
    mov cx,1                   ; Write 1 character
    int 10h
    pop dx
    pop cx
    pop bx
    pop ax
    ret
clear_position endp

;----------------------------------------
; PROCEDURE: check_collisions
; Checks for wall, self, fruit, and bomb collisions
; Sets game_over flag if collision with wall, self, or bomb
;----------------------------------------
check_collisions proc
    ; Check wall collisions
    mov al,head_x
    cmp al,LEFT
    jle hit_wall               ; Hit left wall
    cmp al,RIGHT
    jge hit_wall               ; Hit right wall
    mov al,head_y
    cmp al,TOP
    jle hit_wall               ; Hit top wall
    cmp al,BOTTOM
    jge hit_wall               ; Hit bottom wall
    
    ; Check self collision (collision with own body)
    mov cl,body_length
    dec cl                     ; Don't check head
    jz check_fruit             ; Skip if no body segments
    lea si,body                ; Start of body array
check_loop:
    mov dl,[si]                ; Body segment Y
    mov dh,[si+1]              ; Body segment X
    mov al,head_x
    cmp al,dl                  ; Compare head X with segment X
    jne next_segment
    mov al,head_y
    cmp al,dh                  ; Compare head Y with segment Y
    je hit_self                ; Collision detected
next_segment:
    add si,2                   ; Move to next segment
    loop check_loop
    
check_fruit:
    ; Check fruit collision
    mov al,head_x
    cmp al,fruit_x
    jne check_bomb
    mov al,head_y
    cmp al,fruit_y
    jne check_bomb
    
    ; Fruit collision - grow snake and increase score
    inc body_length            ; Increase snake length
    inc word ptr score         ; Increase score
    mov fruit_active,0         ; Deactivate fruit
    
    ; Generate new fruit (keep existing bomb)
    call generate_fruit_only
    call show_score            ; Update score display
    jmp no_collision
    
check_bomb:
    ; Check bomb collision
    mov al,head_x
    cmp al,bomb_x
    jne no_collision
    mov al,head_y
    cmp al,bomb_y
    jne no_collision
    mov game_over,1            ; Set game over flag
    ret
    
hit_wall:
hit_self:
    mov game_over,1            ; Set game over flag
    ret
    
no_collision:
    ret
check_collisions endp

;----------------------------------------
; PROCEDURE: generate_fruit_only
; Generates a new fruit position without affecting bomb
; Ensures fruit doesn't overlap with snake head or bomb
;----------------------------------------
generate_fruit_only proc
fruit_gen_only:
    call better_random
    and ax,00111111b           ; Limit X coordinate range
    mov bx,COLS-2
    xor dx,dx
    div bx
    add dl,LEFT+1
    mov fruit_x,dl
    
    call better_random
    and ax,00011111b           ; Limit Y coordinate range
    mov bx,ROWS-2
    xor dx,dx
    div bx
    add dl,TOP+1
    mov fruit_y,dl
    
    ; Check if fruit overlaps with snake head
    mov al,fruit_x
    cmp al,head_x
    jne check_bomb_overlap
    mov al,fruit_y
    cmp al,head_y
    je fruit_gen_only          ; Overlap, regenerate
    
check_bomb_overlap:
    ; Check if fruit overlaps with bomb
    mov al,fruit_x
    cmp al,bomb_x
    jne fruit_ok
    mov al,fruit_y
    cmp al,bomb_y
    je fruit_gen_only          ; Overlap, regenerate
    
fruit_ok:
    mov fruit_active,1         ; Activate new fruit
    ret
generate_fruit_only endp

;----------------------------------------
; PROCEDURE: update_display
; Updates the screen by clearing old positions and drawing new ones
;----------------------------------------
update_display proc
    ; Clear old tail position if snake has body and didn't just grow
    mov al,body_length
    cmp al,1
    jle draw_head              ; Skip if no body
    
    ; Calculate position of last body segment to clear
    mov cl,al
    dec cl                     ; Last segment index
    mov al,2                   ; 2 bytes per segment
    mul cl                     ; Calculate offset
    lea si,body                ; Body array address
    add si,ax                  ; Point to last segment
    mov dh,[si+1]              ; Last segment Y
    mov dl,[si]                ; Last segment X
    call clear_position        ; Clear old tail position
    
draw_head:
    ; Draw new head position
    mov bl,head                ; Head character
    mov dh,head_y              ; New head Y
    mov dl,head_x              ; New head X
    call write_char            ; Draw head
    
    ; Draw first body segment at old head position
    mov al,body_length
    cmp al,1
    jle draw_items_refresh     ; Skip if no body
    mov bl,'o'                 ; Body segment character
    mov dh,[last_head_y]       ; Old head Y (now first body segment)
    mov dl,[last_head_x]       ; Old head X (now first body segment)
    call write_char            ; Draw body segment
    
draw_items_refresh:
    call draw_items            ; Redraw fruit and bomb
    ret
update_display endp

;----------------------------------------
; PROCEDURE: show_score
; Displays the current score at top-left of screen
;----------------------------------------
show_score proc
    mov dx,0000h               ; Cursor at top-left (0,0)
    call set_cursor
    lea bx,scoremsg            ; "Score: " string
    call write_string          ; Display score label
    mov ax,score               ; Load score value
    call display_number        ; Display score number
    ret
show_score endp

;----------------------------------------
; PROCEDURE: show_game_over
; Displays game over screen with final score
;----------------------------------------
show_game_over proc
    mov ax,0003h               ; Clear screen
    int 10h
    
    cmp game_over,1
    jne quit_only              ; Skip if game didn't end (quit pressed)
    
    mov dx,0c0ch               ; Center position for game over message
    call set_cursor
    lea bx,gameovermsg         ; "Game Over!" string
    call write_string

quit_only:
    mov dx,0e0ch               ; Position for score display
    call set_cursor
    lea bx,scoremsg            ; "Score: " string
    call write_string
    mov ax,score               ; Load final score
    call display_number        ; Display final score
    
    mov dx,1000h               ; Position for quit message
    call set_cursor
    lea bx,quitmsg             ; "Thanks for playing!" string
    call write_string
    
    mov ah,07h                 ; Wait for key press
    int 21h
    ret
show_game_over endp

;----------------------------------------
; PROCEDURE: slow_delay
; Creates a delay to control game speed
; Uses nested loops for timing
;----------------------------------------
slow_delay proc
    push cx
    mov cx,02h                 ; Outer loop counter
outer_loop:
    push cx
    mov cx,0FFFFh              ; Inner loop counter
inner_loop:
    nop                        ; No operation (waste time)
    loop inner_loop
    pop cx
    loop outer_loop
    pop cx
    ret
slow_delay endp

;----------------------------------------
; PROCEDURE: set_cursor
; Sets the cursor position
; Input: DH = row, DL = column
;----------------------------------------
set_cursor proc
    push ax
    push bx
    mov ah,02h                 ; Set cursor position function
    mov bh,0                   ; Page 0
    int 10h                    ; BIOS interrupt
    pop bx
    pop ax
    ret
set_cursor endp

;----------------------------------------
; PROCEDURE: write_char
; Writes a character at current cursor position
; Input: BL = character, DH = row, DL = column
;----------------------------------------
write_char proc
    push ax
    push bx
    push cx
    push dx
    call set_cursor            ; Position cursor
    mov ah,0ah                 ; Write character function
    mov al,bl                  ; Character to write
    mov cx,1                   ; Write 1 character
    int 10h
    pop dx
    pop cx
    pop bx
    pop ax
    ret
write_char endp

;----------------------------------------
; PROCEDURE: write_string
; Writes a null-terminated string at current position
; Input: BX = string address, DH = start row, DL = start column
;----------------------------------------
write_string proc
    push ax
    push bx
    push cx
    push dx
print_loop:
    mov al,[bx]                ; Get character from string
    cmp al,0                   ; Check for null terminator
    je done_print              ; End of string
    mov ah,0ah                 ; Write character function
    mov cx,1                   ; Write 1 character
    int 10h
    inc bx                     ; Move to next character
    inc dl                     ; Move to next column
    call set_cursor            ; Update cursor position
    jmp print_loop
done_print:
    pop dx
    pop cx
    pop bx
    pop ax
    ret
write_string endp

;----------------------------------------
; PROCEDURE: display_number
; Displays a number in decimal format
; Input: AX = number to display
;----------------------------------------
display_number proc
    push ax
    push bx
    push cx
    push dx
    mov cx,0                   ; Digit counter
    mov bx,10                  ; Divisor for decimal conversion
div_loop:
    xor dx,dx                  ; Clear DX for division
    div bx                     ; Divide AX by 10
    push dx                    ; Push remainder (digit)
    inc cx                     ; Count digits
    test ax,ax                 ; Check if quotient is zero
    jnz div_loop               ; Continue if not zero
print_digits:
    pop dx                     ; Get digit from stack
    add dl,'0'                 ; Convert to ASCII
    mov ah,02h                 ; Display character function
    int 21h                    ; DOS interrupt
    loop print_digits          ; Print all digits
    pop dx
    pop cx
    pop bx
    pop ax
    ret
display_number endp

end main