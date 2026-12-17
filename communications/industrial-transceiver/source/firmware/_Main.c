#include "pic18f4520.h"
#include "config.h"
#include "pwm.h"
#include "adc.h"
#include <xc.h>

int main(void)
{
    OSCCON = 0b01000011; // frequencia de operação usando oscilador interno = 1MHz
        
    adcInit();  //inicializa o ADC, aproximadamente 900 amostras por segundo
    pwmInit();             // Inicializa o PWM
    
    unsigned int adval = 0;
    float temp = 0;

    for(;;)
    {
        temp = adcRead();
        temp = temp - (0.036 * temp);   //remove 3% do valor para calibrar a saida

        
        adval = (unsigned int)temp; //fazendo cast pra coneverter pra inteiro
        
        if(adval <= 176) pwmSet(176);
        else pwmSet(adval);

    }    
}
