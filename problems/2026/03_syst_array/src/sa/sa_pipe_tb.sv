module sa_pipe_tb;

localparam SIZE       = 4;
localparam A_WIDTH    = 16;
localparam C_WIDTH    = A_WIDTH + A_WIDTH + $clog2(SIZE);
localparam L          = 4;
localparam N_TESTS    = 30;

logic clk;  initial clk = 0; always #1 clk = ~clk;

logic rst_n = 0;

logic [SIZE-1:0][A_WIDTH-1:0] i_a   = '0;
logic                         i_we  = 0;
logic                         i_vld = 0;
logic                         o_rdy;

logic [SIZE-1:0][C_WIDTH-1:0] o_c;
logic                         o_vld;
logic                         i_rdy = 0;

sa_pipe #(
    .SIZE    (SIZE   ),
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH),
    .L       (L      )
) u_sa_pipe (
    .clk   (clk  ),
    .rst_n (rst_n),

    .i_a   (i_a  ),
    .i_we  (i_we ),
    .i_vld (i_vld),
    .o_rdy (o_rdy),

    .o_c   (o_c  ),
    .o_vld (o_vld),
    .i_rdy (i_rdy)
);

logic [A_WIDTH-1:0]           mat_a  [SIZE][SIZE];
logic [A_WIDTH-1:0]           mat_b  [SIZE][SIZE];
logic [SIZE-1:0][C_WIDTH-1:0] gold_q [$];

int err_cnt = 0;
int c_cnt   = 0;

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

task automatic send(input logic we, input logic [SIZE-1:0][A_WIDTH-1:0] a);
    if ($urandom_range(0, 3) == 0) begin
        i_vld = 0;
        @(negedge clk);
    end

    i_vld = 1;
    i_we  = we;
    i_a   = a;

    while (!o_rdy)
        @(negedge clk);

    @(negedge clk);
    i_vld = 0;
endtask

task automatic write();
    logic [SIZE-1:0][A_WIDTH-1:0] col;

    for (int n = 0; n < SIZE; n++) begin
        for (int k = 0; k < SIZE; k++)
            col[k] = mat_b[k][SIZE-1-n];
        send(1, col);
    end
endtask

task automatic compute();
    logic [SIZE-1:0][A_WIDTH-1:0] row;

    for (int i = 0; i < SIZE; i++) begin
        for (int k = 0; k < SIZE; k++)
            row[k] = mat_a[i][k];
        send(0, row);
    end
endtask

task automatic backpressure();
    i_rdy = $urandom_range(0, 1);
endtask

task automatic compare();
    logic [SIZE-1:0][C_WIDTH-1:0] gold;

    @(negedge clk);
    backpressure();

    if (o_vld && i_rdy) begin
        gold = gold_q.pop_front();

        for (int j = 0; j < SIZE; j++) begin
            if (o_c[j] !== gold[j]) begin
                err_cnt++;
                $error("MISMATCH row %0d c[%0d]: dut=%0h golden=%0h", c_cnt / SIZE, j, o_c[j], gold[j]);
            end
            c_cnt++;
        end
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
        write();
        compute();
    end

    while (gold_q.size() != 0)
        @(negedge clk);

    if (err_cnt == 0)
        $display("SA matches golden model (%0d o_c checks).", c_cnt);

    $finish;
end

endmodule
