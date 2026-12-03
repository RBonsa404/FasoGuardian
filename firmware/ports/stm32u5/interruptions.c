/* Gestionnaires d'interruption propres au bracelet. SVC, PendSV et SysTick appartiennent à FreeRTOS ; TIM6 sert de
 * base de temps à la bibliothèque ST (stm32u5xx_hal_timebase_tim_template.c). */
#include "carte.h"
#include "modem.h"

void USART1_IRQHandler(void)
{
    uint32_t etat = USART1->ISR;
    if ((etat & (USART_ISR_ORE | USART_ISR_FE | USART_ISR_NE | USART_ISR_PE)) != 0U) {
        USART1->ICR = USART_ICR_ORECF | USART_ICR_FECF | USART_ICR_NECF | USART_ICR_PECF;
    }
    while ((USART1->ISR & USART_ISR_RXNE_RXFNE) != 0U) {
        modem_octet_recu((uint8_t)USART1->RDR);
    }
}

void NMI_Handler(void)
{
    carte_erreur_fatale();
}

void HardFault_Handler(void)
{
    carte_erreur_fatale();
}

void MemManage_Handler(void)
{
    carte_erreur_fatale();
}

void BusFault_Handler(void)
{
    carte_erreur_fatale();
}

void UsageFault_Handler(void)
{
    carte_erreur_fatale();
}

void SecureFault_Handler(void)
{
    carte_erreur_fatale();
}
