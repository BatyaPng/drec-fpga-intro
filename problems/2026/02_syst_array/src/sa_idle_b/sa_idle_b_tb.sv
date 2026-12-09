module sa_idle_b_tb;

localparam SIZE    = 4;
localparam A_WIDTH = 16;
localparam C_WIDTH = A_WIDTH + A_WIDTH + $clog2(SIZE);
localparam N_TESTS = 20;

logic clk;  initial clk = 0; always #1 clk = ~clk;

// stimulus before skew

logic                         we    = 0;
logic                         a_vld = 0;
logic [SIZE-1:0][A_WIDTH-1:0] a     = '0;
logic                         c_vld = 0;

// skew: row i and column j are delayed by i and j cycles

logic [A_WIDTH-1:0] i_a     [SIZE];
logic               i_a_vld [SIZE];
logic               i_c_vld [SIZE];

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_skew
        sr #(
            .WIDTH  (A_WIDTH    ),
            .DEPTH  (i          )
        ) u_sr_a (
            .clk    (clk        ),

            .i_data (a[i]       ),
            .i_vld  (a_vld      ),

            .o_data (i_a[i]     ),
            .o_vld  (i_a_vld[i] )
        );

        sr #(
            .WIDTH  (1          ),
            .DEPTH  (i          )
        ) u_sr_c (
            .clk    (clk        ),

            .i_data (1'b0       ),
            .i_vld  (c_vld      ),

            .o_data (           ),
            .o_vld  (i_c_vld[i] )
        );
    end
endgenerate

// dut inst

logic [C_WIDTH-1:0] o_c     [SIZE];
logic               o_c_vld [SIZE];

sa_idle_b #(
    .SIZE    (SIZE    ),
    .A_WIDTH (A_WIDTH ),
    .C_WIDTH (C_WIDTH )
) u_sa_idle_b (
    .clk     (clk     ),

    .i_a     (i_a     ),
    .i_a_vld (i_a_vld ),

    .i_c_vld (i_c_vld ),

    .i_we    (we      ),

    .o_c     (o_c     ),
    .o_c_vld (o_c_vld )
);

// golden model

logic [A_WIDTH-1:0] mat_a  [SIZE][SIZE];
logic [A_WIDTH-1:0] mat_b  [SIZE][SIZE];
logic [C_WIDTH-1:0] gold_c [SIZE][SIZE];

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

    for (int i = 0; i < SIZE; i++)
        for (int j = 0; j < SIZE; j++) begin
            mat_a[i][j] = max ? '1 : A_WIDTH'($urandom);
            mat_b[i][j] = max ? '1 : A_WIDTH'($urandom);

            a[i * SIZE + j] = 64'(mat_a[i][j]);
            b[i * SIZE + j] = 64'(mat_b[i][j]);
        end

    matrix_mul(SIZE, a, b, c);

    for (int i = 0; i < SIZE; i++)
        for (int j = 0; j < SIZE; j++)
            gold_c[i][j] = C_WIDTH'(c[i * SIZE + j]);
endtask

// compare

int err_cnt = 0;
int c_cnt   = 0;
int row_cnt [SIZE];

function automatic bit compare(
    input string              name,
    input logic [C_WIDTH-1:0] dut,
    input logic [C_WIDTH-1:0] golden
);
    if (dut !== golden) begin
        err_cnt++;
        $error("MISMATCH %s: dut=%0h golden=%0h", name, dut, golden);
        return 1'b0;
    end

    return 1'b1;
endfunction

always @(negedge clk)
    for (int j = 0; j < SIZE; j++)
        if (o_c_vld[j]) begin
            if (row_cnt[j] >= SIZE) begin
                err_cnt++;
                $error("EXTRA o_c_vld in column %0d", j);
            end
            else begin
                void'(compare($sformatf("c[%0d][%0d]", row_cnt[j], j), o_c[j], gold_c[row_cnt[j]][j]));
                row_cnt[j]++;
                c_cnt++;
            end
        end

// stimulus

// whole vector at once: verilator 5.020 loses a[0] if it is driven by element
function automatic logic [SIZE-1:0][A_WIDTH-1:0] a_row(input int i);
    for (int k = 0; k < SIZE; k++)
        a_row[k] = mat_a[i][k];
endfunction

function automatic logic [SIZE-1:0][A_WIDTH-1:0] b_column(input int n);
    for (int k = 0; k < SIZE; k++)
        b_column[k] = mat_b[k][SIZE-1-n];
endfunction

task automatic idle();
    @(posedge clk);
    we    <= 0;
    a_vld <= 0;
    c_vld <= 0;
endtask

task automatic random_idle(input bit en);
    if (en)
        repeat ($urandom_range(0, 2))
            idle();
endtask

// b column SIZE-1 goes first, we on every one
task automatic write(input bit with_idle);
    for (int n = 0; n < SIZE; n++) begin
        random_idle(with_idle);
        @(posedge clk);
        we    <= 1;
        a_vld <= 1;
        c_vld <= 0;
        a     <= b_column(n);
    end
    idle();
endtask

// one row of a per cycle
task automatic compute(input bit with_idle);
    for (int i = 0; i < SIZE; i++) begin
        random_idle(with_idle);
        @(posedge clk);
        we    <= 0;
        a_vld <= 1;
        c_vld <= 1;
        a     <= a_row(i);
    end
    idle();
endtask

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;

    for (int t = 0; t < N_TESTS; t++) begin
        gen_matrices(t == 0);
        for (int j = 0; j < SIZE; j++)
            row_cnt[j] = 0;

        write(t >= N_TESTS / 2);
        compute(t >= N_TESTS / 2);

        repeat (3 * SIZE) idle();

        for (int j = 0; j < SIZE; j++)
            if (row_cnt[j] != SIZE) begin
                err_cnt++;
                $error("MISSING o_c in column %0d: got %0d of %0d", j, row_cnt[j], SIZE);
            end
    end

    if (err_cnt == 0)
        $display("SA_IDLE_B matches golden model (%0d o_c checks).", c_cnt);

    $finish;
end

endmodule
