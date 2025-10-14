// --- Ejercicio: Encender LED por 3 segundos con un botón ---
    .section .text
    .syntax unified
    .thumb

    .global main
    .global init_led
    .global init_button
    .global init_systick
    .global SysTick_Handler

// --- Sección de datos para el contador de tiempo ---------------------------
    .section .data
    .align 4
led_timer_countdown: .word 0     // Contador para los 3 segundos. 0 = Inactivo.

// --- Sección de código -----------------------------------------------------
    .section .text

// --- Definiciones de registros para LD2 (PA5) -------------------------------
    .equ RCC_BASE,       0x40021000         @ Base de RCC
    .equ RCC_AHB2ENR,    RCC_BASE + 0x4C    @ Enable GPIOx clock (AHB2ENR)
    .equ GPIOA_BASE,     0x48000000         @ Base de GPIOA
    .equ GPIOA_MODER,    GPIOA_BASE + 0x00  @ Mode register
    .equ GPIOA_ODR,      GPIOA_BASE + 0x14  @ Output data register
    .equ LD2_PIN,        5                  @ Pin del LED LD2

// --- Definiciones de registros para el Botón B1 (PC13) ----------------------
    .equ GPIOC_BASE,     0x48000800         @ Base de GPIOC
    .equ GPIOC_MODER,    GPIOC_BASE + 0x00  @ Mode register
    .equ GPIOC_IDR,      GPIOC_BASE + 0x10  @ Input data register
    .equ B1_PIN,         13                 @ Pin del Botón B1

// --- Definiciones de registros para SysTick ---------------------------------
    .equ SYST_CSR,       0xE000E010         @ Control and status
    .equ SYST_RVR,       0xE000E014         @ Reload value register
    .equ SYST_CVR,       0xE000E018         @ Current value register
    .equ HSI_FREQ,       4000000            @ Reloj interno por defecto (4 MHz)

// --- Programa principal -----------------------------------------------------
main:
    bl init_led
    bl init_button      // Llama a la nueva función para configurar el botón
    bl init_systick
    
    b loop    // Inicia el bucle principal esperando una pulsación


loop:
    // Lee el estado del botón. Sigue en el bucle mientras no esté presionado.
    movw r0, #:lower16:GPIOC_IDR
    movt r0, #:upper16:GPIOC_IDR
    ldr  r1, [r0]
    ubfx r6, r1, #B1_PIN, #1  // r6 = estado del botón (0=presionado)

    cmp r6, #0           // ¿Está presionado?
    bne loop   // Si no, sigue esperando

    // --- El botón ha sido presionado ---
    
    // 1. Encender el LED
    movw r0, #:lower16:GPIOA_ODR
    movt r0, #:upper16:GPIOA_ODR
    ldr  r1, [r0]
    orr  r1, r1, #(1 << LD2_PIN) // Pone a 1 el bit del LED para encenderlo
    str  r1, [r0]

    // 2. Iniciar el contador de 3 segundos
    movw r2, #:lower16:led_timer_countdown
    movt r2, #:upper16:led_timer_countdown
    movs r3, #3
    str  r3, [r2]      // Pone el valor 3 en nuestra variable contador



init_led:

    movw  r0, #:lower16:RCC_AHB2ENR
    movt  r0, #:upper16:RCC_AHB2ENR
    ldr   r1, [r0]
    orr   r1, r1, #(1 << 0)
    str   r1, [r0]

    movw  r0, #:lower16:GPIOA_MODER
    movt  r0, #:upper16:GPIOA_MODER
    ldr   r1, [r0]
    bic   r1, r1, #(0b11 << (LD2_PIN * 2))
    orr   r1, r1, #(0b01 << (LD2_PIN * 2))
    str   r1, [r0]
    bx    lr

// --- NUEVO: Inicialización de GPIOC PC13 para el Botón B1 -------------------
init_button:

 init_button:
    @ --- Habilitar reloj del puerto GPIOC ---
    movw  r0, #:lower16:RCC_AHB2ENR      @ Carga la parte baja de la dirección del registro RCC_AHB2ENR en r0
    movt  r0, #:upper16:RCC_AHB2ENR      @ Carga la parte alta → ahora r0 = dirección completa de RCC_AHB2ENR
    ldr   r1, [r0]                       @ Lee el contenido actual de RCC_AHB2ENR y lo guarda en r1
    orr   r1, r1, #(1 << 2)              @ Activa el bit 2 → habilita el reloj para GPIOC
    str   r1, [r0]                       @ Escribe el nuevo valor en RCC_AHB2ENR

    @ --- Configurar PC13 como entrada ---
    movw  r0, #:lower16:GPIOC_MODER      @ Carga parte baja de la dirección de GPIOC_MODER en r0
    movt  r0, #:upper16:GPIOC_MODER      @ Carga parte alta → ahora r0 = dirección completa de GPIOC_MODER
    ldr   r1, [r0]                       @ Lee el valor actual de GPIOC_MODER en r1
    bic   r1, r1, #(0b11 << (13 * 2))    @ Limpia los bits 26-27 (correspondientes a PC13) → queda en 00 (entrada)
    str   r1, [r0]                       @ Escribe de nuevo en GPIOC_MODER, dejando PC13 en modo entrada

    bx    lr                             @ Retorna de la subrutina (vuelve a la dirección en el link register)

// --- Inicialización de Systick para generar un "tick" de 1s -----------------
init_systick:

    movw  r0, #:lower16:SYST_RVR
    movt  r0, #:upper16:SYST_RVR
    movw  r1, #:lower16:HSI_FREQ
    movt  r1, #:upper16:HSI_FREQ
    subs  r1, r1, #1                       @ reload = 4 000 000 - 1
    str   r1, [r0]

    movw  r0, #:lower16:SYST_CSR
    movt  r0, #:upper16:SYST_CSR
    movs  r1, #(1 << 0)|(1 << 1)|(1 << 2)  @ ENABLE=1, TICKINT=1, CLKSOURCE=1
    str   r1, [r0]
    bx    lr

// --- Manejador de la interrupción SysTick (Lógica del contador) -------------
    .thumb_func
SysTick_Handler:
    // Carga la dirección y el valor de nuestro contador
    movw  r0, #:lower16:led_timer_countdown
    movt  r0, #:upper16:led_timer_countdown
    ldr   r1, [r0]

    // Comprueba si el contador está activo (es mayor que 0)
    cmp   r1, #0
    beq   exit_handler    // Si es 0, no hay nada que hacer, salir.

    // Si está activo, lo decrementa en 1
    subs  r1, r1, #1
    str   r1, [r0]        // Guarda el nuevo valor

    // Comprueba si el contador AHORA es 0 (significa que los 3s acaban de terminar)
    cmp   r1, #0
    bne   exit_handler    // Si no es 0, todavía no es tiempo, salir.

    // --- Si llegamos aquí, el tiempo ha expirado ---
    // Apagar el LED
    movw  r2, #:lower16:GPIOA_ODR
    movt  r2, #:upper16:GPIOA_ODR
    ldr   r3, [r2]
    bic   r3, r3, #(1 << LD2_PIN) // Pone a 0 el bit del LED
    str   r3, [r2]

exit_handler:
    bx    lr