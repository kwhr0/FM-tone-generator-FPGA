#ifndef _TYPES_H_
#define _TYPES_H_

#define TEST	0

typedef signed char s8;
typedef signed short s16;
typedef signed int s32;
typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned int uint;

#define UART_RX (*(u8 *)0xc0000)
#define SPI_IN	(*(u8 *)0xc0001)
#define INPUT	(*(u8 *)0xc0002)
#define UNDER	(*(u8 *)0xc0003)

#define UART_TX	(*(u8 *)0xc0000)
#define SPI_OUT	(*(u8 *)0xc0001)
#define CARD	(*(u8 *)0xc0004)
#define VOLUME 	(*(u8 *)0xc0005)
#define FM(a)	(*(u32 *)(0x80000 + ((a) << 2)))

#define KEY_LEFT	'='
#define KEY_RIGHT	'/'
#define KEY_UP		'*'
#define KEY_RETURN	0x0d
#define KEY_ESCAPE	0x1b
#define KEY_V_UP	'+'
#define KEY_V_DOWN	'-'

#define tx_rdy()		(INPUT & 1)
#define rx_valid()		(INPUT & 2)
#define spi_busy()		(INPUT & 4)
#define fm_busy()		(INPUT & 8)

#endif
