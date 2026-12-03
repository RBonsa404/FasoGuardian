/*
 * Mise en route de la carte : horloges (HSI16, sans PLL : 16 MHz suffisent et tiennent dans la plage de tension
 * la plus basse), broches dans un état sûr (modem éteint, mémoire coupée, signaux éteints), périphériques.
 */
#include "carte.h"

UART_HandleTypeDef carte_uart;
I2C_HandleTypeDef carte_i2c;
TSC_HandleTypeDef carte_tsc;
RNG_HandleTypeDef carte_rng;
IWDG_HandleTypeDef carte_chien;

static void horloges(void)
{
    __HAL_RCC_PWR_CLK_ENABLE();
    if (HAL_PWREx_ControlVoltageScaling(PWR_REGULATOR_VOLTAGE_SCALE4) != HAL_OK) {
        carte_erreur_fatale();
    }
    RCC_OscInitTypeDef oscillateurs = {0};
    oscillateurs.OscillatorType = RCC_OSCILLATORTYPE_HSI | RCC_OSCILLATORTYPE_HSI48 | RCC_OSCILLATORTYPE_LSI;
    oscillateurs.HSIState = RCC_HSI_ON;
    oscillateurs.HSICalibrationValue = RCC_HSICALIBRATION_DEFAULT;
    oscillateurs.HSI48State = RCC_HSI48_ON;
    oscillateurs.LSIState = RCC_LSI_ON;
    oscillateurs.PLL.PLLState = RCC_PLL_NONE;
    if (HAL_RCC_OscConfig(&oscillateurs) != HAL_OK) {
        carte_erreur_fatale();
    }
    RCC_ClkInitTypeDef bus = {0};
    bus.ClockType = RCC_CLOCKTYPE_SYSCLK | RCC_CLOCKTYPE_HCLK | RCC_CLOCKTYPE_PCLK1 | RCC_CLOCKTYPE_PCLK2 | RCC_CLOCKTYPE_PCLK3;
    bus.SYSCLKSource = RCC_SYSCLKSOURCE_HSI;
    bus.AHBCLKDivider = RCC_SYSCLK_DIV1;
    bus.APB1CLKDivider = RCC_HCLK_DIV1;
    bus.APB2CLKDivider = RCC_HCLK_DIV1;
    bus.APB3CLKDivider = RCC_HCLK_DIV1;
    if (HAL_RCC_ClockConfig(&bus, FLASH_LATENCY_1) != HAL_OK) {
        carte_erreur_fatale();
    }
    RCC_PeriphCLKInitTypeDef sources = {0};
    sources.PeriphClockSelection = RCC_PERIPHCLK_USART1 | RCC_PERIPHCLK_I2C1 | RCC_PERIPHCLK_RNG;
    sources.Usart1ClockSelection = RCC_USART1CLKSOURCE_HSI;
    sources.I2c1ClockSelection = RCC_I2C1CLKSOURCE_HSI;
    sources.RngClockSelection = RCC_RNGCLKSOURCE_HSI48;
    if (HAL_RCCEx_PeriphCLKConfig(&sources) != HAL_OK) {
        carte_erreur_fatale();
    }
}

static void sortie(GPIO_TypeDef *port, uint32_t broches, GPIO_PinState repos)
{
    HAL_GPIO_WritePin(port, broches, repos);
    GPIO_InitTypeDef reglage = {.Pin = broches, .Mode = GPIO_MODE_OUTPUT_PP, .Pull = GPIO_NOPULL, .Speed = GPIO_SPEED_FREQ_LOW};
    HAL_GPIO_Init(port, &reglage);
}

static void entree(GPIO_TypeDef *port, uint32_t broches, uint32_t rappel)
{
    GPIO_InitTypeDef reglage = {.Pin = broches, .Mode = GPIO_MODE_INPUT, .Pull = rappel};
    HAL_GPIO_Init(port, &reglage);
}

static void alternative(GPIO_TypeDef *port, uint32_t broches, uint32_t mode, uint32_t rappel, uint8_t fonction)
{
    GPIO_InitTypeDef reglage = {.Pin = broches, .Mode = mode, .Pull = rappel, .Speed = GPIO_SPEED_FREQ_LOW, .Alternate = fonction};
    HAL_GPIO_Init(port, &reglage);
}

static void broches(void)
{
    __HAL_RCC_GPIOA_CLK_ENABLE();
    __HAL_RCC_GPIOB_CLK_ENABLE();
    __HAL_RCC_GPIOC_CLK_ENABLE();
    __HAL_RCC_GPIOH_CLK_ENABLE();
    /* PA15 et PB15 portent les rappels « dead battery » de l'UCPD : ils fausseraient ACC_INT1 et NETLIGHT. */
    HAL_PWREx_DisableUCPDDeadBattery();

    /* Modem éteint, interrupteur ouvert, PWRKEY et RESET relâchés. */
    sortie(CARTE_MODEM_EN_PORT, CARTE_MODEM_EN_BROCHE | CARTE_RESET_BROCHE, GPIO_PIN_RESET);
    sortie(CARTE_PWRKEY_PORT, CARTE_PWRKEY_BROCHE, GPIO_PIN_RESET);
    sortie(CARTE_DTR_PORT, CARTE_DTR_BROCHE, GPIO_PIN_RESET);
    sortie(CARTE_UART_PORT, CARTE_UART_RTS, GPIO_PIN_RESET);
    /* Signaux éteints. Le buzzer passe ensuite sur TIM15. */
    sortie(CARTE_LED_PORT, CARTE_LED_R | CARTE_LED_G | CARTE_LED_B | CARTE_VIBREUR_BROCHE | CARTE_BUZZER_BROCHE, GPIO_PIN_RESET);
    /* Mémoire et thermistance non employées : alimentation coupée, lignes en analogique pour ne rien rétro-alimenter. */
    sortie(CARTE_FLASH_PWR_PORT, CARTE_FLASH_PWR_BROCHE, GPIO_PIN_SET);
    sortie(CARTE_NTC_EN_PORT, CARTE_NTC_EN_BROCHE, GPIO_PIN_RESET);
    GPIO_InitTypeDef analogique = {.Pin = CARTE_FLASH_CS_BROCHE | GPIO_PIN_5 | GPIO_PIN_6 | GPIO_PIN_7 | GPIO_PIN_3,
                                   .Mode = GPIO_MODE_ANALOG, .Pull = GPIO_NOPULL};
    HAL_GPIO_Init(GPIOA, &analogique);

    /* Le translateur tire ses entrées vers la masse : pas de rappel ici. */
    entree(CARTE_STATUS_PORT, CARTE_STATUS_BROCHE | CARTE_NETLIGHT_BROCHE | CARTE_RI_BROCHE, GPIO_NOPULL);
    entree(CARTE_UART_PORT, CARTE_UART_CTS, GPIO_NOPULL);
    entree(CARTE_SOS_PORT, CARTE_SOS_BROCHE, GPIO_PULLUP);
    entree(CARTE_BOUCLE_PORT, CARTE_BOUCLE_BROCHE | CARTE_CHG_INT_BROCHE | CARTE_JAUGE_BROCHE | CARTE_ACC_INT_BROCHE, GPIO_NOPULL);

    alternative(CARTE_UART_PORT, CARTE_UART_TX | CARTE_UART_RX, GPIO_MODE_AF_PP, GPIO_PULLUP, GPIO_AF7_USART1);
    alternative(CARTE_I2C_PORT, CARTE_I2C_SCL | CARTE_I2C_SDA, GPIO_MODE_AF_OD, GPIO_NOPULL, GPIO_AF4_I2C1);
    alternative(CARTE_TSC_PORT, CARTE_TSC_CS, GPIO_MODE_AF_OD, GPIO_NOPULL, GPIO_AF9_TSC);
    alternative(CARTE_TSC_PORT, CARTE_TSC_EL, GPIO_MODE_AF_PP, GPIO_NOPULL, GPIO_AF9_TSC);
    alternative(CARTE_BUZZER_PORT, CARTE_BUZZER_BROCHE, GPIO_MODE_AF_PP, GPIO_NOPULL, GPIO_AF14_TIM15);
}

static void liaison_modem(void)
{
    __HAL_RCC_USART1_CLK_ENABLE();
    carte_uart.Instance = USART1;
    carte_uart.Init.BaudRate = 115200;
    carte_uart.Init.WordLength = UART_WORDLENGTH_8B;
    carte_uart.Init.StopBits = UART_STOPBITS_1;
    carte_uart.Init.Parity = UART_PARITY_NONE;
    carte_uart.Init.Mode = UART_MODE_TX_RX;
    carte_uart.Init.HwFlowCtl = UART_HWCONTROL_NONE;
    carte_uart.Init.OverSampling = UART_OVERSAMPLING_16;
    carte_uart.Init.OneBitSampling = UART_ONE_BIT_SAMPLE_DISABLE;
    carte_uart.Init.ClockPrescaler = UART_PRESCALER_DIV1;
    if (HAL_UART_Init(&carte_uart) != HAL_OK) {
        carte_erreur_fatale();
    }
    /* Réception par interruption, octet par octet, dans le tampon circulaire du pilote AT (modem.c). */
    HAL_NVIC_SetPriority(USART1_IRQn, 5, 0);
    HAL_NVIC_EnableIRQ(USART1_IRQn);
    SET_BIT(USART1->CR1, USART_CR1_RXNEIE_RXFNEIE);
}

static void bus_capteurs(void)
{
    __HAL_RCC_I2C1_CLK_ENABLE();
    carte_i2c.Instance = I2C1;
    /* 100 kHz depuis HSI16 : PRESC 0, SCLDEL 3, SDADEL 0, SCLH 61, SCLL 91. */
    carte_i2c.Init.Timing = 0x00303D5BUL;
    carte_i2c.Init.OwnAddress1 = 0;
    carte_i2c.Init.AddressingMode = I2C_ADDRESSINGMODE_7BIT;
    carte_i2c.Init.DualAddressMode = I2C_DUALADDRESS_DISABLE;
    carte_i2c.Init.GeneralCallMode = I2C_GENERALCALL_DISABLE;
    carte_i2c.Init.NoStretchMode = I2C_NOSTRETCH_DISABLE;
    if (HAL_I2C_Init(&carte_i2c) != HAL_OK) {
        carte_erreur_fatale();
    }
}

static void electrode(void)
{
    __HAL_RCC_TSC_CLK_ENABLE();
    carte_tsc.Instance = TSC;
    carte_tsc.Init.CTPulseHighLength = TSC_CTPH_2CYCLES;
    carte_tsc.Init.CTPulseLowLength = TSC_CTPL_2CYCLES;
    carte_tsc.Init.SpreadSpectrum = DISABLE;
    carte_tsc.Init.SpreadSpectrumDeviation = 1;
    carte_tsc.Init.SpreadSpectrumPrescaler = TSC_SS_PRESC_DIV1;
    carte_tsc.Init.PulseGeneratorPrescaler = TSC_PG_PRESC_DIV4;
    carte_tsc.Init.MaxCountValue = TSC_MCV_8191;
    carte_tsc.Init.IODefaultMode = TSC_IODEF_OUT_PP_LOW;
    carte_tsc.Init.SynchroPinPolarity = TSC_SYNC_POLARITY_FALLING;
    carte_tsc.Init.AcquisitionMode = TSC_ACQ_MODE_NORMAL;
    carte_tsc.Init.MaxCountInterrupt = DISABLE;
    carte_tsc.Init.ChannelIOs = TSC_GROUP1_IO2;
    carte_tsc.Init.ShieldIOs = 0;
    carte_tsc.Init.SamplingIOs = TSC_GROUP1_IO1;
    if (HAL_TSC_Init(&carte_tsc) != HAL_OK) {
        carte_erreur_fatale();
    }
}

static void buzzer(void)
{
    /* TIM15 canal 1 en MLI ; la fréquence est réglée à chaque son (signaux.c). Sortie forcée basse au repos. */
    __HAL_RCC_TIM15_CLK_ENABLE();
    TIM15->PSC = 0;
    TIM15->ARR = 3999;
    TIM15->CCR1 = 0;
    TIM15->CCMR1 = (4U << TIM_CCMR1_OC1M_Pos) | TIM_CCMR1_OC1PE;
    TIM15->CCER = TIM_CCER_CC1E;
    TIM15->BDTR = TIM_BDTR_MOE;
    TIM15->CR1 = TIM_CR1_ARPE;
    TIM15->EGR = TIM_EGR_UG;
}

static void hasard(void)
{
    __HAL_RCC_RNG_CLK_ENABLE();
    carte_rng.Instance = RNG;
    carte_rng.Init.ClockErrorDetection = RNG_CED_ENABLE;
    if (HAL_RNG_Init(&carte_rng) != HAL_OK) {
        carte_erreur_fatale();
    }
}

static void chien_de_garde(void)
{
    /* LSI 32 kHz / 1024 = 31,25 Hz ; 1 875 coups = 60 s, au-delà des plus longues attentes du modem. */
    carte_chien.Instance = IWDG;
    carte_chien.Init.Prescaler = IWDG_PRESCALER_1024;
    carte_chien.Init.Reload = 1875;
    carte_chien.Init.Window = IWDG_WINDOW_DISABLE;
    carte_chien.Init.EWI = 0;
    if (HAL_IWDG_Init(&carte_chien) != HAL_OK) {
        carte_erreur_fatale();
    }
}

void carte_init(void)
{
    HAL_Init();
    horloges();
    HAL_ICACHE_ConfigAssociativityMode(ICACHE_1WAY);
    HAL_ICACHE_Enable();
    broches();
    liaison_modem();
    bus_capteurs();
    electrode();
    buzzer();
    hasard();
    chien_de_garde();
}

void carte_erreur_fatale(void)
{
    __disable_irq();
    __HAL_RCC_GPIOB_CLK_ENABLE();
    CARTE_LED_PORT->BSRR = CARTE_LED_R;
    for (;;) {
        /* Le chien de garde, s'il tourne, redémarre la carte. */
    }
}
