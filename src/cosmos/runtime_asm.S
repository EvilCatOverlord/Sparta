/* Sparta/src/cosmos/runtime_asm.S
 * Minimal ring-3 assembly runtime helper required because AsterismLang
 * reserves the intrinsic alias `rt_streq`, so it cannot be defined as an
 * Asterism function in the same object. C-ABI: (rdi=a, rsi=b) -> eax 0/1.
 */
.section .text
.global rt_streq
rt_streq:
  cmpq %rsi, %rdi
  je .Lsame
  testq %rdi, %rdi
  jz .Ldiff
  testq %rsi, %rsi
  jz .Ldiff
  xorl %eax, %eax
.Lloop:
  movzbl (%rdi,%rax), %edx
  cmpb (%rsi,%rax), %dl
  jne .Ldiff
  testb %dl, %dl
  jz .Lsame
  incq %rax
  jmp .Lloop
.Lsame:
  movl $1, %eax
  ret
.Ldiff:
  xorl %eax, %eax
  ret
.section .note.GNU-stack,"",@progbits
