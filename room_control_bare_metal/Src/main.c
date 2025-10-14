#include "gpio.h"
#include "systick.h"
#include "rcc.h"
#include "uart.h"
#include "nvic.h"
#include "tim.h"
#include "room_control.h"

// Flags para eventos
volatile uint8_t button_event = 0;
volatile char uart_event_char = 0;

volatile uint32_t ms_counter = 0;

int main(void)
{
    
// Función local para inicializar periféricos

  // Inicialización del sistema
    rcc_init();

    // Configuración de GPIOs
    init_gpio(GPIOA, 5,  0x01, 0x00, 0x01, 0x00, 0x00);  // LD2 (heartbeat)
    init_gpio(GPIOC, 13, 0x00, 0x00, 0x01, 0x01, 0x00);

 // --- Ticks y UART ---
    init_systick();     // SysTick 1 ms (ms_counter se incrementa en SysTick_Handler)
    init_gpio_uart();   // PA2/PA3 AF7
    init_uart();        // 115200 8N1

    // --- App: PWM en PA6 + estados (IDLE/OCCUPIED) ---
    room_control_app_init();

    // --- Interrupciones: botón y UART RX ---
    nvic_exti_pc13_button_enable();
    nvic_usart2_irq_enable();

    uart_send_string("Sistema Inicializado!\r\n");


    while (1) {
        if (button_event) {
            button_event = 0;
            room_control_on_button_press();
        }
        if (uart_event_char) {
            char c = uart_event_char;
            uart_event_char = 0;
            room_control_on_uart_receive(c);
        }
        // Llamar a la función de actualización periódica
        room_control_update();
    }
}

