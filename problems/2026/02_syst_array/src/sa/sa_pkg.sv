package sa_pkg;

localparam SIZE = 4;
localparam A_WIDTH = 16;
localparam MATRIX_WIDTH = A_WIDTH * SIZE - SIZE;
localparam C_WIDTH = A_WIDTH * SIZE - SIZE;

typedef struct {
    logic [MATRIX_WIDTH-1:0] matrix [SIZE][SIZE];
} matrix_t;

endpackage
