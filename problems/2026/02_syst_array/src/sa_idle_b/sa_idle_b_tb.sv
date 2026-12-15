module sa_idle_b_tb;

localparam SIZE    = 4;
localparam A_WIDTH = 16;
localparam C_WIDTH = A_WIDTH + A_WIDTH + $clog2(SIZE);
localparam N_TESTS = 20;

logic clk;  initial clk = 0; always #1 clk = ~clk;

logic rst_n = 0;

logic                         we    = 0;
logic                         a_vld = 0;
logic [SIZE-1:0][A_WIDTH-1:0] a     = '0;
logic                         c_vld = 0;

logic [A_WIDTH-1:0] i_a     [SIZE];
logic               i_a_vld [SIZE];
logic               i_c_vld [SIZE];

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_in
        assign i_a[i]     = a[i];
        assign i_a_vld[i] = a_vld;
        assign i_c_vld[i] = c_vld;
    end
endgenerate

logic [C_WIDTH-1:0] o_c     [SIZE];
logic               o_c_vld [SIZE];

sa_idle_b #(
    .SIZE    (SIZE   ),
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH)
) u_sa_idle_b (
    .clk     (clk    ),
    .rst_n   (rst_n  ),

    .i_a     (i_a    ),
    .i_a_vld (i_a_vld),

    .i_c_vld (i_c_vld),

    .i_we    (we     ),

    .o_c     (o_c    ),
    .o_c_vld (o_c_vld)
);

logic [A_WIDTH-1:0] mat_a  [SIZE][SIZE];
logic [A_WIDTH-1:0] mat_b  [SIZE][SIZE];
logic [SIZE-1:0][C_WIDTH-1:0] gold_q [$];

import "DPI-C" function void matrix_mul(
    input  int              size,
    input  longint unsigned a [SIZE*SIZE],
    input  longint unsigned b [SIZE*SIZE],
    output longint unsigned c [SIZE*SIZE]
);

task automatic gen_matrices(input bit max);
    longint unsigned a [SIZE*SIZE];
    longint unsigned b [SIZE*SIZE];
    longint unsigned c [SIZE*SIZE];
    logic [SIZE-1:0][C_WIDTH-1:0] row;

    for (int i = 0; i < SIZE; i++)
        for (int j = 0; j < SIZE; j++) begin
            mat_a[i][j] = max ? '1 : A_WIDTH'($urandom);
            mat_b[i][j] = max ? '1 : A_WIDTH'($urandom);

            a[i * SIZE + j] = 64'(mat_a[i][j]);
            b[i * SIZE + j] = 64'(mat_b[i][j]);
        end

    matrix_mul(SIZE, a, b, c);

    for (int i = 0; i < SIZE; i++) begin
        for (int j = 0; j < SIZE; j++)
            row[j] = C_WIDTH'(c[i * SIZE + j]);
        gold_q.push_back(row);
    end
endtask

int err_cnt = 0;
int c_cnt   = 0;

function automatic logic [SIZE-1:0][A_WIDTH-1:0] a_row(input int i);
    for (int k = 0; k < SIZE; k++)
        a_row[k] = mat_a[i][k];
endfunction

function automatic logic [SIZE-1:0][A_WIDTH-1:0] b_column(input int n);
    for (int k = 0; k < SIZE; k++)
        b_column[k] = mat_b[k][SIZE-1-n];
endfunction

task automatic write(input bit with_idle);
    for (int n = 0; n < SIZE; n++) begin
        if (with_idle)
            repeat ($urandom_range(0, 2)) begin
                @(posedge clk);
                we    <= 0;
                a_vld <= 0;
                c_vld <= 0;
            end

        @(posedge clk);
        we    <= 1;
        a_vld <= 1;
        c_vld <= 0;
        a     <= b_column(n);
    end
    @(posedge clk);
    we    <= 0;
    a_vld <= 0;
    c_vld <= 0;
endtask

task automatic compute(input bit with_idle);
    for (int i = 0; i < SIZE; i++) begin
        if (with_idle)
            repeat ($urandom_range(0, 2)) begin
                @(posedge clk);
                we    <= 0;
                a_vld <= 0;
                c_vld <= 0;
            end

        @(posedge clk);
        we    <= 0;
        a_vld <= 1;
        c_vld <= 1;
        a     <= a_row(i);
    end
    @(posedge clk);
    we    <= 0;
    a_vld <= 0;
    c_vld <= 0;
endtask

task automatic compare();
    logic [SIZE-1:0][C_WIDTH-1:0] gold;

    @(negedge clk);
    while (!o_c_vld[0])
        @(negedge clk);

    gold = gold_q.pop_front();

    for (int j = 0; j < SIZE; j++) begin
        if (o_c[j] !== gold[j]) begin
            err_cnt++;
            $error("MISMATCH row %0d c[%0d]: dut=%0h golden=%0h", c_cnt / SIZE, j, o_c[j], gold[j]);
        end
        c_cnt++;
    end
endtask

initial
    forever
        compare();

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;

    repeat (4) @(negedge clk);
    rst_n = 1;

    for (int t = 0; t < N_TESTS; t++) begin
        gen_matrices(t == 0);
        write(t >= N_TESTS / 2);
        compute(t >= N_TESTS / 2);
    end

    while (gold_q.size() != 0)
        @(posedge clk);

    if (err_cnt == 0)
        $display("SA_IDLE_B matches golden model (%0d o_c checks).", c_cnt);

    $finish;
end

endmodule
