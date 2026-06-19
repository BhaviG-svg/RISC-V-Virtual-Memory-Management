.section .text
.global main

main:

    la      t0, m_trap_handler
    csrw    mtvec, t0

    la      t0, s_trap_handler
    csrw    stvec, t0

    la      t0, supervisor
    csrw    mepc, t0

    li      t0, (3 << 11)       
    csrc    mstatus, t0         
    li      t0, (1 << 11)       
    csrs    mstatus, t0

    mret                       


m_trap_handler:
    csrr    t0, mcause
    j       m_trap_handler

s_trap_handler:
    csrr    t0, scause
    j       s_trap_handler


supervisor:
################ Initialize your page tables here ################

    la      t0, l3_pt
    la      t1, l2_pt
    srli    t1, t1, 12
    slli    t1, t1, 10
    ori     t1, t1, 0x01
    sd      t1, 0(t0)

    la      t0, l2_pt
    la      t1, l1_usr
    srli    t1, t1, 12
    slli    t1, t1, 10
    ori     t1, t1, 0x01
    sd      t1, 0(t0)              

    la      t1, l1_id
    srli    t1, t1, 12
    slli    t1, t1, 10
    ori     t1, t1, 0x01
    sd      t1, 16(t0)              

    la      t0, l1_usr
    la      t1, l0_usr
    srli    t1, t1, 12
    slli    t1, t1, 10
    ori     t1, t1, 0x01
    sd      t1, 0(t0)

    la      t0, l1_id
    la      t1, l0_id
    srli    t1, t1, 12
    slli    t1, t1, 10
    ori     t1, t1, 0x01
    li      t2, 768
    add     t0, t0, t2
    sd      t1, 0(t0)

    la      t0, l0_id
    li      t1, 0x8C000
    slli    t1, t1, 10
    li      t2, 0xCF                
    or      t1, t1, t2
    sd      t1, 0(t0)              

    la      t0, l0_usr
    li      t1, 0x8C001
    slli    t1, t1, 10
    li      t2, 0xDF                
    or      t1, t1, t2
    sd      t1, 0(t0)              

    li      t3, 1                  
data_map_loop:
    li      t1, 0x8C001            
    add     t1, t1, t3             
    slli    t1, t1, 10
    li      t2, 0xDF
    or      t1, t1, t2
    slli    t4, t3, 3              
    la      t0, l0_usr
    add     t0, t0, t4
    sd      t1, 0(t0)              
    addi    t3, t3, 1
    li      t5, 2                  
    blt     t3, t5, data_map_loop  

    la      t0, l3_pt
    srli    t0, t0, 12             
    li      t1, 9
    slli    t1, t1, 60             
    or      t0, t0, t1
    la      t1, satp_config
    sd      t0, 0(t1)

    li      t0, (1 << 8)
    csrc    sstatus, t0


################ DO NOT MODIFY THESE INSTRUCTIONS ################
    la t1, satp_config # load satp val
	ld t2, 0(t1)
	sfence.vma zero, zero
	csrrw zero, satp, t2
	sfence.vma zero, zero

	li t4, 0
	csrrw zero, sepc, t4
	sret
####################################################################


.org 0x1000
user_code:
    la      t0, var1
    ld      t1, 0(t0)               # t1 = 1

    la      t0, var2
    ld      t2, 0(t0)               # t2 = 2

    la      t0, var3
    ld      t3, 0(t0)               # t3 = 3

    la      t0, var4
    ld      t4, 0(t0)               # t4 = 4

loop:
    j       loop

.section .data
.align 12

var1: .dword 1
var2: .dword 2
var3: .dword 3
var4: .dword 4

.align 3
satp_config: .dword 0

.align 12
l3_pt:      .zero 4096
.align 12
l2_pt:      .zero 4096
.align 12
l1_id:      .zero 4096
.align 12
l1_usr:     .zero 4096
.align 12
l0_id:      .zero 4096
.align 12
l0_usr:     .zero 4096