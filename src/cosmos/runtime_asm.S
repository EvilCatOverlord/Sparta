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
/* Float bitcast helpers for AsterismLang bitcast intrinsics in
 * --emit-ring0-object mode (the ring0 emitter does not include them;
 * the native runtime emits rt_u32_as_f32 etc. into its own image).
 * SysV: u32/i32 args in edi, f32/f64 args in xmm0, results mirrored. */
.globl rt_u32_as_f32
rt_u32_as_f32:
  movd %edi, %xmm0
  ret
.globl rt_f32_bits
rt_f32_bits:
  cvtsd2ss %xmm0, %xmm0
  movd %xmm0, %eax
  ret
.section .note.GNU-stack,"",@progbits
