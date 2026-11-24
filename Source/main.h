#ifndef _MAIN_H
#define _MAIN_H

#include <stdint.h>
#include <avr/eeprom.h>
#include <avr/pgmspace.h>
#include "hardware.h"
#include "ffft.h"
#include "mygccdef.h"
#include "asmutil.h"
#include "data.h"
#include "strings.h"
#include "display.h"
#include "bitmaps.h"
#include "games.h"
#include "qix.h"

// Oscilloscope Global variables, using GPIO for optimized access
#define Srate       GPIO0   // Sampling rate
#define CH1ctrl     GPIO1   // CH1 controls
#define CH2ctrl     GPIO2   // CH2 controls
#define CHDctrl     GPIO3   // CHD controls 1
#define CHDmask     GPIO4   // Mask inputs
#define Trigger     GPIO5   // MSO Trigger
#define Mcursors    GPIO6   // MSO Cursors
#define Display     GPIO7   // Display options
#define MFFT        GPIO8   // MSO FFT Options and mode settings
#define Sweep       GPIO9   // Sweep Options
#define Sniffer     GPIOA   // Sniffer controls
#define MStatus     GPIOB   // MSO Trigger mode and cursors
#define Misc        GPIOC   // Miscellaneous bits
#define Index       GPIOD   // sample index
#define Menu        GPIOE   // Menu
#define Buttons     GPIOF   // Current buttons pressed

// CH1ctrl bits    (GPIO1)
// CH2ctrl bits    (GPIO2)
#define chon        0       // Channel on
#define chx10       1       // x10 probe
#define derivative  2       // Math: derivative
#define acdc        3       // AC/DC Select
#define chinvert    4       // Invert channel
#define chaverage   5       // Average samples
#define chmath      6       // Math (Subtract or Multiply active)
#define submult     7       // Math: Multiply

// CHDctrl bits    (GPIO3)
#define digchon     0       // Channel on
#define pull        1       // Pull input
#define pullup      2       // Pull up / down
#define low         3       // Thick line when logic '0'
#define digchinvert 4       // Invert channel
#define hexs        5       // Serial Hex Display
#define hexp        6       // Parallel Hex Display
#define ascii       7       // Use ASCII with UART and SPI Sniffer

// Trigger bits    (GPIO5)
#define normal      0       // Normal trigger
#define single      1       // Single trigger
#define autotrg     2       // Auto trigger
#define trigdir     3       // trigger falling or rising
#define round       4       // Sniffer circular buffer
#define slope       5       // Trigger mode edge or slope
#define window      6       // Window trigger
#define edge        7       // Edge trigger
                            // Dual Edge trigger if others not set

// Mcursors bits    (GPIO6)
#define roll        0       // Roll scope on slow sampling rates
#define autocur     1       // Auto cursors
#define track       2       // Track vertical with horizontal
#define cursorh1    3       // CH1 Horizontal Cursor on
#define cursorh2    4       // CH2 Horizontal Cursor on
#define cursorv     5       // Vertical Cursor on
#define reference   6       // Reference waveforms on
#define singlesniff 7       // Stop when Sniffer buffer is full

// Display bits     (GPIO7) // Display options
#define grid0       0       // Grid settings (2 bits)
#define grid1       1
#define elastic     2       // Average on successive traces
#define screenshot  3       // Take a screenshot
#define trgtimeout  4       // Trigger timed out
#define persistent  5       // Persistent Display
#define line        6       // Continuous Drawing
#define showset     7       // Show scope settings (time/div volts/div)

// MFFT bits        (GPIO8)
#define hamming     0       // FFT Hamming window
#define hann        1       // FFT Hann window
#define blackman    2       // FFT Blackman window
#define uselog      3       // Apply logarithm to FFT
#define iqfft       4       // Perform IQFFT
#define scopemode   5       // MSO mode
#define xymode      6       // XY mode
#define fftmode     7       // FFT mode
                            // Meter mode enabled when other modes are 0

// Sweep bits       (GPIO9)
#define SWAcceldir  0       // Acceleration direction
#define SWAccel     1       // Accelerate
#define swdown      2       // Sweep direction
#define pingpong    3       // Ping Pong Sweep
#define SweepF      4       // Sweep Frequency
#define SweepA      5       // Sweep Amplitude
#define SweepO      6       // Sweep Offset
#define SweepD      7       // Sweep Duty Cycle

// Sniffer bits    (GPIOA)
#define baud0       0       // UART Baud rate
#define baud1       1       // UART Baud rate
#define baud2       2       // UART Baud rate
#define uart0       3       // UART Data bits
#define uart1       4       // UART Data bits
#define parmode     5       // Use UART parity
#define parity      6       // UART parity odd or even
#define stopbit     7       // UART 1 or 2 stop bits
#define SSINV       5       // SPI Invert Select
#define CPOL        6       // SPI Clock Polarity
#define CPHA        7       // SPI Clock Phase

// MStatus bits     (GPIOB)
#define update      0       // Update
#define updateawg   1       // Update AWG
#define updatemso   2       // Settings changed, need to call Apply() function
#define gosniffer   3       // Enter protocol sniffer
#define stop        4       // Scope stopped
#define triggered   5       // Scope triggered
#define vdc         6       // Calculate VDC
#define vp_p        7       // Calculate VPP
                            // Calculate frequency if other bits are 0
                            // Counter if both bits are 1

// Misc             (GPIOC) // Miscellaneous bits
#define keyrep      0       // Automatic key repeat
#define negative    1       // Print Negative font
#define bigfont     2       // Small or large font, this bit is normally 0
#define redraw      3       // Redraw screen
#define sacquired   4       // Data has been acquired (for slow sampling)
#define slowacq     5       // Acquired one set of samples a slow sampling rates
#define userinput   6       // Valid input received
#define not_used    7       // unused bit

// Watch Global variables, using GPIO for optimized access
#define NOW         0       // Address of Now variables
#define NowSecond   GPIO0   // Second          [0-59]
#define NowMinute   GPIO1   // Minute          [0-59]
#define NowHour     GPIO2   // Hour            [0-23]
#define NowDay      GPIO3   // Day             [1-31]
#define NowMonth    GPIO4   // Month           [1-12]
#define NowYear     GPIO5   // Year since 1944
#define NowWeekDay  GPIO6   // Day of the Week [0-6] Sunday is 0
#define AlarmHour   GPIO7   // Alarm Hour
#define AlarmMinute GPIO8   // Alarm Minute
#define SecTimeout  GPIO9   // Remaining seconds to display seconds
#define BattLevel   GPIOA   // Battery Level (0 to 11)
                            // Status and Miscellaneous bits
#define WatchBits   GPIOC   // Watch Bits
#define WSettings   GPIOD   // Watch Settings
                            // Menu
                            // Current buttons pressed

// MStatus          (GPIOB) - Status and Miscellaneous bits
#define update      0       // Update
#define countdwn    1       // Count Down is active
#define alarm_on    2       // Alarm on
#define temp_bit    3       // Temporary bit
//#define           4       // 
//#define           5       // 
#define goback      6       // Stay in function until exit
#define sound_on    7       // Sound is active

// WatchBits        (GPIOC) -  Watch Volatile bits - some bits are shared
#define keyrep      0       // Automatic key repeat
#define negative    1       // Print Negative font
#define enter       2       // Enter input
#define redraw      3       // Redraw screen
#define dateChanged 4       // Date Changed
#define hourChanged 5       // Hour Changed
#define userinput   6       // Valid input received
#define disp_select 7       // Select active display buffer

// WSettings       (GPIOD) -  Watch Persistent Settings
#define PostYear    0       // Display Year at the end
#define PostMonth   1       // Display Month after day
#define time24      2       // 24 Hour format
#define analog_face 3       // Display analog watch
#define style       4       // Two styles on each face
#define ShowMoon    5       // Show Moon icon
#define ShowSun     6       // Show Sunrise and Sunset
#define hourbeep    7       // On the hour beep

// Key              (GPIOF) // Key input
#define KBR         0       // Button Bottom Right pressed
#define K3          1       // Button Top 3 pressed
#define K2          2       // Button Top 2 pressed
#define K1          3       // Button Top 1 pressed
#define KBL         4       // Button Bottom Left pressed
#define KML         5       // Button Middle Left pressed
#define KUR         6       // Button Upper Right pressed
#define KUL         7       // Button Upper Left pressed

void CPU_Fast(void);
void KeyInput(uint8_t in);          // Decode a key pattern, as the key ISR does
void CPU_Slow(void);
void MSO(void);
void CalibrateOffset(void);
void CCPWrite( volatile uint8_t * address, uint8_t value );
int16_t MeasureVin(uint8_t scale);

#define MEASURE_VCC     0x10
#define MEASURE_VREF    0x70
int16_t MeasureIntV(uint8_t channel);

#define Cos(a)  Sin((a)+64)

extern uint8_t EEMEM EESleepTime;     // Sleep timeout in minutes

typedef struct {
    int8_t  offset;             // Channel offset
    uint8_t max;                // Maximum value
    uint8_t min;                // Minimum value
    uint8_t vpp;                // Peak to peak
    uint8_t f;                  // Maximum frequency
} ACHANNEL;

typedef struct {
    uint8_t CH1data[256];       // CH1 Samples
    uint8_t CH2data[256];       // CH2 Samples
    uint8_t CHDdata[256];       // CHD Samples
    uint8_t frame;              // Frame number
    uint8_t index;              // Index number
} SCOPE_DATA;

// Big buffer to store large but temporary data
typedef union {
    struct {
        union {
            struct {
                complex_t   bfly[FFT_N];	// FFT buffer: (re16,im16)*256 = 1024 bytes
                uint8_t     magn[FFT_N];	// Magnitude output: 128 bytes, IQ: 256 bytes
            } FFT;
            struct {
                int8_t      TempCH1[2048];		// CH1 Temp data
                int8_t      TempCH2[2048];		// CH2 Temp data
                uint8_t     TempCHD[2048];      // CHD Temp data
            };
        };
        // The meter reading and the settings that produced it, stamped where the
        // value or f is computed ('m' sends it in one contiguous block): a host
        // never pairs a number with a separately read Srate or gain, which the
        // auto-setup changes between measurements. gain1/gain2/srate are stamped
        // in Measurements() with the value; fsrate in the pass that computes f.
        struct {
            union {
                int16_t Vdc[2];         // Channel 1 and Channel 2 DC
                uint32_t MeterFreq;
            };
            uint8_t gain1, gain2, srate, fsrate;
        } Meter;
        // Next to Meter so 'm' sends the whole reading in one copy (interface.c)
        struct {
            ACHANNEL CH1;                   // Analog Channel 1
            ACHANNEL CH2;                   // Analog Channel 2
        };
        uint8_t  adjusting;                 // Auto setup adjusting step
        uint16_t slowval;                   // Slow sampling rate time value
        uint16_t slow_count;
        uint32_t slow_sum1;
        uint32_t slow_sum2;
        uint8_t slow_prev1;                 // Previous samples for the derivative
        uint8_t slow_prev2;
        uint8_t slow_first;                 // Set by Apply(): next sample has no previous one
        uint8_t old_s, old_g1, old_g2;      // sampling, gains before entering meter mode
        uint8_t shortcuti;                  // shortcut index
        SCOPE_DATA DC;                      // Data samples
    } SCOPE;
    struct {
        int8_t AWGTemp1[BUFFER_AWG];
        int8_t AWGTemp2[BUFFER_AWG];
    } AWGDATA;
    struct {
        struct {
            union {
                struct {
                    uint8_t RX[BUFFER_SERIAL];
                    uint8_t TX[BUFFER_SERIAL];
                } Serial;
                struct {
                    uint8_t decoded[BUFFER_I2C];
                    uint8_t addr_ack[BUFFER_I2C/4+1];
                } I2C;
                struct {
                    uint8_t decoded[BUFFER_SERIAL*2];
                };
            } data;
            volatile uint16_t indrx;    // RX index
            volatile uint16_t indtx;    // TX index
        };
        uint8_t databits;           // UART Data bits
        uint8_t *addr_ack_ptr;      // pointer to address or data (packed bits)
        uint8_t *data_ptr;
        uint8_t addr_ack_pos;       // counter for keeping track of all bits / location for DMA
        uint16_t baud;              // Baud rate
        // I2C decoder state (logic.c, PORTC ISRs): set at every sniffer start
        volatile uint8_t i2c_acc;   // bits of the byte in progress, behind a marker bit
        volatile uint8_t i2c_first; // 1 = the byte after a START (the address)
        volatile uint8_t i2c_byte;  // last decoded byte, DMA CH1's source
    } LOGIC;
    struct {
        uint8_t oldHour, oldMinute, oldSecond, oldBattery;
        uint8_t AlarmSecond;
        uint8_t AlarmTune;          // Alarm Tune
        uint8_t AlarmIndex;         // Index of next alarm
    } TIME;
    struct {
        uint8_t level;            // Level (Sets thinking time)
        uint8_t Player1, Player2;
        #define CHESS_U 128       /* D() Stack array size (think depth), 4minimum */
        struct {
            short q,l,e;          /* Args: (q,l)=window, e=current eval. score         */
            short m,v,            /* m=value of best move so far, v=current evaluation */
            V,P;
            unsigned char E,z,n;  /* Args: E=e.p. sqr.; z=level 1 flag; n=depth        */
            signed char r;        /* step vector current ray                           */
            unsigned char j,      /* j=loop over directions (rays) counter             */
            B,d,                 /* B=board scan start, d=iterative deepening counter */
            h,C,                 /* h=new ply depth?, C=ply depth?                    */
            u,p,                 /* u=moving piece, p=moving piece type               */
            x,y,                 /* x=origin square, y=target square of current move  */
            F,                   /* F=e.p., castling skipped square                   */
            G,                   /* G=castling R origin (corner) square               */
            H,t,                 /* H=capture square, t=piece on capture square       */
            X,Y,                 /* X=origin, Y=target square of best move so far     */
            a;                   /* D() return address state                          */
            unsigned short k;    /* Position-key XOR delta of the current move        */
        } _, SA[CHESS_U],*MP;    /* _=working set, SA=stack array, MP=stack pointer   */
        uint8_t hist_n;          /* Positions recorded since last irreversible move   */
        uint16_t histk[16];      /* Repetition ring: position keys (board + side)     */
        uint8_t  histb[16][64];  /* Repetition ring: board snapshots (valid squares)  */
        uint8_t BMPprev[16];     /* bitmap_safe() column buffer: used while drawing   */
                                 /* chess pieces and the main menu icons.             */
    } CHESS;
    struct {
        uint8_t display_setup[2];
        uint8_t buffer2[DISPLAY_DATA_SIZE];
        uint8_t board[32][32];
        SnakeStruct Player1, Player2;
        uint8_t Fruitx,Fruity;
        uint8_t Fruit;
    } SNAKE;
    structQIX QIX;
} TempData;

// Variables that need to be stored in NVM

// Currently, only these are implemented: (0: SPI; 1: I2C; 2: RS232)
enum protocols { spi, i2c, rs232, irda, onewire, midi };

typedef struct {
//  Type        Name            Index Description
    uint8_t     CH1gain;        // 12 Channel 1 gain
    uint8_t     CH2gain;        // 13 Channel 2 gain
    uint8_t     HPos;           // 14 Horizontal Position
    uint8_t     VcursorA;       // 15 Vertical cursor A
    uint8_t     VcursorB;       // 16 Vertical cursor B
    uint8_t     Hcursor1A;      // 17 CH1 Horizontal cursor A
    uint8_t     Hcursor1B;      // 18 CH1 Horizontal cursor B
    uint8_t     Hcursor2A;      // 19 CH2 Horizontal cursor A
    uint8_t     Hcursor2B;      // 20 CH2 Horizontal cursor B
    uint8_t     Thold;          // 21 Trigger Hold
    uint16_t    Tpost;          // 22 23 Post Trigger
    uint8_t     Tsource;        // 24 Trigger source
    uint8_t     Tlevel;         // 25 Trigger Level
    uint8_t     Window1;        // 26 Window Trigger level 1
    uint8_t     Window2;        // 27 Window Trigger level 2
    uint8_t     Ttimeout;       // 28 Trigger Timeout
    int8_t      CH1pos;         // 29 Channel 1 position
    int8_t      CH2pos;         // 30 Channel 2 position
    uint8_t     CHDpos;         // 31 Channel position
    uint8_t     CHDdecode;      // 32 Decode Protocol
    uint8_t     Sweep1;         // 33 Sweep Start Frequency
    uint8_t     Sweep2;         // 34 Sweep End Frequency
    uint8_t     SWSpeed;        // 35 Sweep Speed
    int8_t      AWGamp;         // 36 Amplitude range: [-128,0]
    uint8_t     AWGtype;        // 37 Waveform type
    uint8_t     AWGduty;        // 38 Duty cycle range: [1,255]
    int8_t      AWGoffset;      // 39 Offset
    uint32_t    AWGdesiredF;    // 40 41 42 43 Desired frequency multiplied by 100
} NVMVAR;

extern TempData T;
extern NVMVAR M;

#endif