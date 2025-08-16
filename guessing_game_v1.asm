includelib kernel32.lib
includelib bcrypt.lib
includelib user32.lib

extern GetStdHandle:PROC
extern WriteConsoleA:PROC
extern ReadConsoleA:PROC
extern BCryptGenRandom:PROC
extern ExitProcess:PROC



.DATA
intro db "Guess what number was randomly chosen, 1 to 10: ", 10, 0 ;50
incor db "Incorrect, try again!", 10, 0 ;23
corct db "Correct!", 10, 0 ;10
inval db "You entered something that was not between 0 and 10, try again", 10, 0 ;65
rstrt db "Enter 'again' to play again, else, press any key to exit", 10, 0 ;58


.DATA?
input BYTE 8 DUP(?)
rand_ BYTE 4 DUP(?)
rrand BYTE 1 DUP(?)
reviv BYTE 8 DUP(?)
trash QWORD ?
hwnd1 QWORD ?
hwnd2 QWORD ?
chari DWORD ?

.CODE
main	PROC
sub		rsp, 40 ;align
start:

;get random number and store remainder in prand
;=========================================================================================================================================================
gen_rand:
	xor		rcx, rcx			;null for hAlgorithm
	lea		rdx, rand_			;buffer (4 bytes)
	mov		r8,  4				;4 bytes
	mov		r9,  2				;use system rng
	call	BCryptGenRandom

;prevent modulo bias, repeat if biased, div by 10, put remainder in prand

	cmp		DWORD PTR [rand_], 4294967290 ;discard biased numbers
	jge		gen_rand

	mov	    eax, DWORD PTR [rand_]	;grab value in input, store in eax (rax if 64 bit) to prepare for division
	xor		rdx, rdx			;remainder
	mov		ecx, 10				;divisor
	
	div		ecx					;do eax/ecx (rand_num / 10)
	
	add		dl,  1				;instead of a range of 0 to 9, we get a range of 1 to 10
	
	mov		[rrand], dl			;store remainder in rrand (remainder [of] rand) , dl because rrand is only 1 byte and dl is the lowest 8 bits, where the remainder lives





;get handles to windows for write/read console, hwnd1 is input, hwnd2 is output
;=========================================================================================================================================================

mov		rcx, -10 				;handle for input
call	GetStdHandle

mov		[hwnd1], rax			;move into label for re-use

mov		rcx, -11 				;handle for output
call	GetStdHandle

mov		[hwnd2], rax			;move into label for re-use


;print intro
;=========================================================================================================================================================
mov		rcx, [hwnd2]			;get handle for output
lea		rdx, intro				;get location of string to print
mov		r8,  50					;number of chars
xor		r9,  r9					;dont care about number of chars printed
push	0						;5th parameter is always null
call	WriteConsoleA			;print

pop		trash					;fix stack after pushing 


;get and normalize input, in a loop for repeat guesses, check input for correctness
;=========================================================================================================================================================
get_input:
	mov		rcx, [hwnd1] 		;get handle for input
	lea		rdx, input			;where to store input (expects bytes)
	mov		r8,  8				;number of chars to read (8 bytes, the size of input)
	lea		r9,  chari			;number of chars entered, chari = char(s) inputted
	push	0					;5th parameter null, but you can use it to add an end-of-string character
	call	ReadConsoleA		;read input (keystrokes, resizing, clicks, etc. are ignored. ReadConsoleInput would give you everything)
	
	pop		trash
	
check_chars_in:						;see how many chars were entered, parse the input, deal with 10 (stored as 2 chars). chars are also in ascii, so we will need to subtract 48 (ascii for 0)
	cmp		BYTE PTR [chari], 3 			;1 + 0 + \n or if something invalid was entered
	jg		clean

check_input:
	
	sub		BYTE PTR [input], 48			;get actual number
	cmp		BYTE PTR [input], 10
	jg		incorrect_input					;catch first char being non number
	mov		r13b, [input]
	cmp		r13b, [rrand]	;compare input to random number
	
	je		print_correct		
	jne		print_incorrect

clean:					         ;load all 8 bytes into rax. QWORD PTR tells masm to load all the values in rax, because as-is, its a byte array and you'd only get the first byte
	mov		rax, QWORD PTR [input]							 
								 ;the users input is stored backwards beginning at the smallest byte 0x00ff. we're discarding anything 
	cmp		BYTE PTR [input + 2], 13      ;check 3rd member of array, if not carrige return, invalid input
	jne		incorrect_input
	and		rax, 000000000000ffffh	
	cmp		al, 49				 ;we're going to ensure this is 1 rather than something else. al is the 1/2 of the smallest parts of rax, al is the lower byte, ah is the higher byte
	jne		incorrect_input
	cmp		ah, 48				 ;same as above but for 0
	jne		incorrect_input
								 
								 
	mov		BYTE PTR [input], 58	;check_input subs 48 so we're adding 58 so that we get 10 at the end
	jmp		check_input
	


;loops for printing correct with the options to exit or restart, loop for incorrect or invalid guesses and jumping back to take input
;=========================================================================================================================================================


print_correct:
	mov		rcx, [hwnd2] 
	lea		rdx, corct
	mov		r8,  10
	xor		r9,  r9
	push	0
	call	WriteConsoleA		 ;printing "correct" string
	
	pop		trash
	
	mov		rcx, [hwnd2]
	lea		rdx, rstrt
	mov		r8,  58
	xor		r9,  r9
	push	0
	call	WriteConsoleA 		 ;exit & restart string, they can enter again/Again to play again
	
	pop		trash
	
	mov		rcx, [hwnd1]
	lea		rdx, reviv
	mov		r8,  8
	lea		r9,  chari
	push	0
	call	ReadConsoleA 		 ;get input for either exit or play again
	
	pop		trash
	
	jmp		compare_again
	
print_incorrect:
	mov		rcx, [hwnd2]
	lea		rdx, incor
	mov		r8,  23
	xor		r9,  r9
	push	0
	call	WriteConsoleA		 ;print incor string
	
	jmp		get_input			 ;jump back to get another input
	

incorrect_input:
	mov		rcx, [hwnd2]
	lea		rdx, inval
	mov		r8,  64
	xor		r9,  r9
	push	0
	call	WriteConsoleA ;print inval string
	
	pop		trash
	
	jmp		get_input ;jump back to input
	
;get restart string, exit
;=========================================================================================================================================================
	
compare_again:
	pop		trash
	
								 ;get user entered string
	mov		rax, QWORD PTR [reviv] 
	mov		r14, 000000ffffffffffh
								 ;remove extra chars
	and		rax,  r14
								 ;compare to 'niaga', how again will be stored note: previously the values in r14 had 6 preceeding 0s. rax deletes those bits, so it didnt work with them included
	mov		r14, 6E69616761h
	cmp		rax, r14
	je		start			 ;compare to 'niagA', how Again will be stored
	mov		r14, 6E69616741h 
	cmp		rax, r14
	je		start
	jmp		exit_				 ;exit
	


exit_:
add		rsp, 48 ;48 because we pop the stack in compare_again because i couldn't figure out how to use ret
mov		rcx, 0
call	ExitProcess ;kill program instead of it hanging
main	ENDP
END
