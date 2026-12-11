module sa_tb;

localparam SIZE       = 4;
localparam A_WIDTH    = 16;
localparam C_WIDTH    = A_WIDTH + A_WIDTH + $clog2(SIZE);
localparam L          = 4;
localparam ADDR_WIDTH = 4;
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

sa #(
    .SIZE       (SIZE      ),
    .A_WIDTH    (A_WIDTH   ),
    .C_WIDTH    (C_WIDTH   ),
    .L          (L         ),
    .ADDR_WIDTH (ADDR_WIDTH)
) u_sa (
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

logic [A_WIDTH-1:0] mat_a [SIZE][SIZE];
logic [A_WIDTH-1:0] mat_b [SIZE][SIZE];

import "DPI-C" function void matrix_mul(
    input  int              size,
    input  longint unsigned a [SIZE*SIZE],
    input  longint unsigned b [SIZE*SIZE],
    output longint unsigned c [SIZE*SIZE]
);

logic [SIZE-1:0][C_WIDTH-1:0] gold_q [$];

logic [SIZE*A_WIDTH:0]        tx_q   [$];

task automatic add_test(input bit max);
    longint unsigned a [SIZE*SIZE];
    longint unsigned b [SIZE*SIZE];
    longint unsigned c [SIZE*SIZE];
    logic [SIZE-1:0][A_WIDTH-1:0] row;
    logic [SIZE-1:0][C_WIDTH-1:0] gold;

    for (int i = 0; i < SIZE; i++)
        for (int j = 0; j < SIZE; j++) begin
            mat_a[i][j] = max ? '1 : A_WIDTH'($urandom);
            mat_b[i][j] = max ? '1 : A_WIDTH'($urandom);

            a[i * SIZE + j] = 64'(mat_a[i][j]);
            b[i * SIZE + j] = 64'(mat_b[i][j]);
        end

    matrix_mul(SIZE, a, b, c);

    for (int n = 0; n < SIZE; n++) begin
        for (int k = 0; k < SIZE; k++)
            row[k] = mat_b[k][SIZE-1-n];
        tx_q.push_back({1'b1, row});
    end

    for (int i = 0; i < SIZE; i++) begin
        for (int k = 0; k < SIZE; k++) begin
            row[k]  = mat_a[i][k];
            gold[k] = C_WIDTH'(c[i * SIZE + k]);
        end
        tx_q.push_back({1'b0, row});
        gold_q.push_back(gold);
    end
endtask

int n_rows  = 0;
int rx_cnt  = 0;
int err_cnt = 0;
int cyc     = 0;

function automatic int phase();
    return 3 * rx_cnt / n_rows;
endfunction

logic [SIZE*A_WIDTH:0] tx;

always @(posedge clk)
    if (rst_n && (!i_vld || o_rdy)) begin
        if (tx_q.size() != 0 && (phase() == 2 || $urandom_range(0, 3) != 0)) begin
            tx     = tx_q.pop_front();
            i_we  <= tx[SIZE*A_WIDTH];
            i_a   <= tx[SIZE*A_WIDTH-1:0];
            i_vld <= 1;
        end
        else
            i_vld <= 0;
    end

always @(posedge clk) begin
    cyc++;
    case (phase())
        0:       i_rdy <= $urandom_range(0, 3) == 0;
        1:       i_rdy <= $urandom_range(0, 3) != 0;
        default: i_rdy <= 1;
    endcase
end

always @(negedge clk)
    if (rst_n && o_vld && i_rdy) begin
        if (rx_cnt >= n_rows) begin
            err_cnt++;
            $error("EXTRA o_c row");
        end
        else begin
            for (int k = 0; k < SIZE; k++)
                if (o_c[k] !== gold_q[rx_cnt][k]) begin
                    err_cnt++;
                    $error("MISMATCH test %0d c[%0d][%0d]: dut=%0h golden=%0h",
                           rx_cnt / SIZE, rx_cnt % SIZE, k, o_c[k], gold_q[rx_cnt][k]);
                end
            rx_cnt++;
        end
    end

always @(negedge clk)
    if (rst_n && u_sa.u_out_buf.i_wr_vld && !u_sa.u_out_buf.o_wr_rdy) begin
        err_cnt++;
        $error("OUT BUFFER OVERFLOW");
    end

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;

    for (int t = 0; t < N_TESTS; t++)
        add_test(t == 0);

    n_rows = gold_q.size();

    repeat (4) @(posedge clk);
    rst_n <= 1;

    for (int t = 0; t < 1000 * n_rows && rx_cnt != n_rows; t++)
        @(posedge clk);

    repeat (8 * L) @(posedge clk);

    if (rx_cnt != n_rows) begin
        err_cnt++;
        $error("MISSING: got %0d of %0d rows", rx_cnt, n_rows);
    end

    if (err_cnt == 0)
        $display("SA matches golden model (%0d rows, %0d cycles).", rx_cnt, cyc);

    $finish;
end

endmodule
