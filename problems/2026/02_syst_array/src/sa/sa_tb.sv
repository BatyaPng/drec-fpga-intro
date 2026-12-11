module sa_tb;

import sa_pkg::*;

logic clk;  initial clk = 0; always #1 clk = ~clk;

logic rst_n = 0;
initial #10 rst_n = ~rst_n;

// dur inst

logic i_we = 0;

logic               i_matrix_vld = 0;
logic [A_WIDTH-1:0] i_matrix [SIZE][SIZE];
initial foreach (i_matrix[i, j]) i_matrix[i][j] = '0;

logic               c_matrix_vld;
logic [C_WIDTH-1:0] c_matrix [SIZE][SIZE];

sa #(
    .SIZE    (SIZE    ),
    .A_WIDTH (A_WIDTH ),
    .C_WIDTH (C_WIDTH )
) u_sa (
    .clk          (clk          ),
    .rst_n        (rst_n        ),
    .i_we         (i_we         ),
    .i_matrix_vld (i_matrix_vld ),
    .i_matrix     (i_matrix     ),
    .o_matrix_vld (c_matrix_vld ),
    .o_matrix     (c_matrix     )
);


import "DPI-C" function void matrix_mul(
    input  longint unsigned a [SIZE][SIZE],
    input  longint unsigned b [SIZE][SIZE],
    output longint unsigned c [SIZE][SIZE]
);

function automatic bit compare(
    input logic [C_WIDTH-1:0] a [SIZE][SIZE],
    input logic [C_WIDTH-1:0] b [SIZE][SIZE],
    input logic [C_WIDTH-1:0] c [SIZE][SIZE]
);
    bit ok = 1'b1;

    longint unsigned a_m [SIZE][SIZE];
    longint unsigned b_m [SIZE][SIZE];
    longint unsigned g_m [SIZE][SIZE];

    foreach (a_m[i, j]) begin
        a_m[i][j] = 64'(a[i][j]);
        b_m[i][j] = 64'(b[i][j]);
    end

    matrix_mul(a_m, b_m, g_m);

    foreach (g_m[i, j]) begin
        if (64'(c[i][j]) !== g_m[i][j]) begin
            ok = 1'b0;
            $error("MISMATCH [%0d,%0d]: dut=%0h golden=%0h",
                   i, j, c[i][j], g_m[i][j]);
        end
    end

    if (ok)
        $display("Matrix multiply matches golden model.");

    return ok;

endfunction

endmodule
