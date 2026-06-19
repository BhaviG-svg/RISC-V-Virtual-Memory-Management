.section .text
.global main



main:
    # Prepare jump to super mode
    li t1, 1
    slli t1, t1, 11   #mpp_mask
    csrs mstatus, t1
    
    la t4, supervisor       #load address of user-space code
    csrrw zero, mepc, t4    #set mepc to user code
    
    la t5, pg_fault_isr
    csrw mtvec, t5
   
    mret

supervisor:
################## Setting up page tables ##############
    # Set value in PTE2 (Initial Mapping)
    li a0,0x81000000
    li a1, 0x82000
    slli a1, a1, 0xa
    ori a1, a1, 0x01 # | - | - | - |V
    sd a1, 16(a0)

    # To set V.A 0x0 -> P.A 0x0
    li a1, 0x82001
    slli a1, a1, 0xa
    ori a1, a1, 0x01 # | - | - | - |V
    sd a1, 0(a0)

    # Set value in PTE1 (Initial Mapping)
    li a0,0x82000000
    li a1, 0x83000
    slli a1, a1, 0xa
    ori a1, a1, 0x01 # | - | - | - |V
    sd a1, 0(a0)

    # Set Frame number in PTE0 (Initial Mapping)
    li a0,0x83000000
    li a1, 0x80000
    slli a1, a1, 0xa
    ori a1, a1, 0xef # D | A | G | - | X | W | R |V
    sd a1, 0(a0)

    li a1, 0x80001
    slli a1, a1, 0xa
    ori a1, a1, 0xef # D | A | G | - | X | W | R |V
    sd a1, 8(a0)

    # Set value in PTE1 (Code Mapping)
    li a0,0x82001000
    li a1, 0x83001
    slli a1, a1, 0xa
    ori a1, a1, 0x01 # | - | - | - |V
    sd a1, 0(a0)

    # Set value in PTE0 (Code Mapping)
    li a0,0x83001000
    li a1, 0x80001
    slli a1, a1, 0xa
    ori a1, a1, 0xfb # D | A | G | U | X | - | R |V
    sd a1, 0(a0)

    # Data Mapping
    li a1, 0x80002
    slli a1, a1, 0xa
    ori a1, a1, 0xf7 # D | A | G | U | - | W | R |V
    sd a1, 8(a0)
    

####################################################################

    # Prepare jump to user mode
    li t1, 0
    slli t1, t1, 8   #spp_mask
    csrs sstatus, t1

    # Configure satp
    la t1, mmu_satp_val 
    ld t2, 0(t1)
    sfence.vma zero, zero
    csrrw zero, satp, t2
    sfence.vma zero, zero

    li t4, 0       # load VA address of user-space code
    csrrw zero, sepc, t4    # set sepc to user code
    
    sret



###################################################################
##################### ADD CODE ONLY HERE  #########################
###################################################################
.align 4
pg_fault_isr:

    csrrw t6, mscratch, t6
    li    t6, 0x81FFF000
    sd    t0,  0(t6)
    sd    t1,  8(t6)
    sd    t2, 16(t6)
    sd    t3, 24(t6)
    sd    t4, 32(t6)
    sd    t5, 40(t6)
    sd    a0, 48(t6)
    sd    a1, 56(t6)
    sd    a2, 64(t6)
    sd    ra, 72(t6)
    sd    sp, 80(t6)
    csrr  t5, mscratch
    sd    t5, 88(t6)

    li    sp, 0x81FFE000

    csrr  t0, mcause
    csrr  a0, mtval

    li    t1, 12
    beq   t0, t1, handle_exec_fault

    li    t1, 13
    beq   t0, t1, handle_mem_fault

    li    t1, 15
    beq   t0, t1, handle_mem_fault

    j     resume_execution
handle_exec_fault:
    la    t1, free_page_ptr
    lwu   t2, 0(t1)          
    
    li    t3, 0x1000
    add   t6, t2, t3
    sw    t6, 0(t1)
    
    li    t3, 0x1000
    add   t6, t2, t3
    sw    t6, 0(t1)

    li    t3, 0x80001000
    mv    t4, t2
    li    t5, 512
clone_page_loop:
    beqz  t5, clone_page_end
    ld    a1, 0(t3)
    sd    a1, 0(t4)
    addi  t3, t3, 8
    addi  t4, t4, 8
    addi  t5, t5, -1
    j     clone_page_loop
clone_page_end:

    li    a1, 0xfb
    mv    a2, t2
    call  create_pte_mapping
    j     resume_execution
handle_mem_fault:
    li    a1, 0xf7
    li    a2, 0x80002000
    call  create_pte_mapping

    j     resume_execution

resume_execution:
    sfence.vma zero, zero

    li    t6, 0x81FFF000
    ld    t1,  8(t6)                # VA of user_counter = saved user t1

    li    a0, 0x80002000
    lw    t2, 0(a0)                 # value of user_counter (read from PA in M-mode)

    csrr  t3, mepc                  # jump address

    mv t1, t1
    mv t2, t2
    mv t3, t3

    ld    t0,  0(t6)
    ld    t4, 32(t6)
    ld    t5, 40(t6)
    ld    a0, 48(t6)
    ld    a1, 56(t6)
    ld    a2, 64(t6)
    ld    ra, 72(t6)
    ld    sp, 80(t6)
    # restore original t6 via mscratch
    ld    t6, 88(t6)
    csrw  mscratch, t6
    csrrw t6, mscratch, t6

    mret

create_pte_mapping:
    addi  sp, sp, -56
    sd    ra,  0(sp)
    sd    s0,  8(sp)
    sd    s1, 16(sp)
    sd    s2, 24(sp)
    sd    s3, 32(sp)
    sd    s4, 40(sp)
    sd    s5, 48(sp)

    mv    s0, a0
    mv    s1, a1
    mv    s2, a2

    srli  s3, s0, 30
    andi  s3, s3, 0x1FF

    srli  s4, s0, 21
    andi  s4, s4, 0x1FF

    srli  s5, s0, 12
    andi  s5, s5, 0x1FF

    li    t0, 0x81000000
    slli  t1, s3, 3
    add   t0, t0, t1
    ld    t1, 0(t0)

    andi  t2, t1, 1
    bnez  t2, pt_lvl2_exists

    la    t2, free_page_ptr
    lwu    t1, 0(t2)
    li    t3, 0x1000
    add   t3, t1, t3
    sw    t3, 0(t2)
    
    mv    t3, t1
    li    t4, 512
clear_pt_lvl1:
    beqz  t4, pt_lvl1_cleared
    sd    zero, 0(t3)
    addi  t3, t3, 8
    addi  t4, t4, -1
    j     clear_pt_lvl1
pt_lvl1_cleared:
    srli  t3, t1, 12
    slli  t3, t3, 10
    ori   t3, t3, 0x01
    sd    t3, 0(t0)
    j     check_pt_lvl1

pt_lvl2_exists:
    srli  t1, t1, 10
    slli  t1, t1, 12
check_pt_lvl1:
    slli  t2, s4, 3
    add   t0, t1, t2
    ld    t1, 0(t0)

    andi  t2, t1, 1
    bnez  t2, pt_lvl1_exists

    la    t2, free_page_ptr
    lwu    t1, 0(t2)
    li    t3, 0x1000
    add   t3, t1, t3
    sw    t3, 0(t2)

    mv    t3, t1
    li    t4, 512
clear_pt_lvl0:
    beqz  t4, pt_lvl0_cleared
    sd    zero, 0(t3)
    addi  t3, t3, 8
    addi  t4, t4, -1
    j     clear_pt_lvl0
pt_lvl0_cleared:
    srli  t3, t1, 12
    slli  t3, t3, 10
    ori   t3, t3, 0x01
    sd    t3, 0(t0)
    j     commit_pte_lvl0

pt_lvl1_exists:
    srli  t1, t1, 10
    slli  t1, t1, 12
commit_pte_lvl0:
    slli  t2, s5, 3
    add   t0, t1, t2
    srli  t1, s2, 12
    slli  t1, t1, 10
    or    t1, t1, s1
    sd    t1, 0(t0)

    ld    ra,  0(sp)
    ld    s0,  8(sp)
    ld    s1, 16(sp)
    ld    s2, 24(sp)
    ld    s3, 32(sp)
    ld    s4, 40(sp)
    ld    s5, 48(sp)
    addi  sp, sp, 56
    ret

###################################################################
###################################################################



.align 12
user_code:
    la t1, 0x210000
    lw t2, 0(t1)
    addi t2, t2, 1
    sw t2, 0(t1)

    la t5, jump_target_addr
    lw t3, 0(t5)
    li t4, 0x2000
    add t3, t3, t4
    sw t3, 0(t5)
    
    jalr x0, t3


.data
.align 12
user_counter:  .word  0
jump_target_addr: .word 0x0000

free_page_ptr: .word 0x80003000

.align 8
mmu_satp_val: .dword 0x8000000000081000