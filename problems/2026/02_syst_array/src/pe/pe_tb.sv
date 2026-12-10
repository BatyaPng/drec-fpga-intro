module pe_tb;

localparam X_WIDTH = 16;
localparam Y_WIDTH = X_WIDTH + X_WIDTH + 2;
localparam N_RAND  = 10000;

logic clk;  initial clk = 0; always #1 clk = ~clk;

logic rst_n = 0;
initial #10 rst_n = ~rst_n;

// dut inst

logic               i_we    = 0;
logic               i_c_vld = 0;
logic [Y_WIDTH-1:0] i_c     = 0;
logic               i_a_vld = 0;
logic [X_WIDTH-1:0] i_a     = 0;

logic               o_we;
logic               o_c_vld;
logic [Y_WIDTH-1:0] o_c;
logic               o_a_vld;
logic [X_WIDTH-1:0] o_a;

pe #(
    .X_WIDTH (X_WIDTH ),
    .Y_WIDTH (Y_WIDTH )
) u_pe (
    .clk     (clk     ),
    .rst_n   (rst_n   ),

    .i_we    (i_we    ),
    .o_we    (o_we    ),

    .i_c_vld (i_c_vld ),
    .i_c     (i_c     ),
    .o_c_vld (o_c_vld ),
    .o_c     (o_c     ),

    .i_a_vld (i_a_vld ),
    .i_a     (i_a     ),
    .o_a_vld (o_a_vld ),
    .o_a     (o_a     )
);

// golden model

logic               gold_we_ff;
logic               gold_c_vld_ff;
logic [Y_WIDTH-1:0] gold_c_ff;
logic               gold_a_vld_ff;
logic [X_WIDTH-1:0] gold_a_ff;
logic [X_WIDTH-1:0] gold_b_ff;
logic               gold_b_vld_ff = 0;

always_ff @(posedge clk) begin
    gold_we_ff    <= i_we;
    gold_c_vld_ff <= i_a_vld & i_c_vld;
    gold_c_ff     <= Y_WIDTH'(i_a) * Y_WIDTH'(gold_b_ff) + i_c;
    gold_a_vld_ff <= i_a_vld;
    gold_a_ff     <= i_a;
end

always_ff @(posedge clk)
    if (i_we & i_a_vld) begin
        gold_b_ff     <= i_a;
        gold_b_vld_ff <= 1'b1;
    end

// compare

int err_cnt = 0;
int c_cnt   = 0;

function automatic bit compare(
    input string              name,
    input logic [Y_WIDTH-1:0] dut,
    input logic [Y_WIDTH-1:0] golden
);
    if (dut !== golden) begin
        err_cnt++;
        $error("MISMATCH %s: dut=%0h golden=%0h", name, dut, golden);
        return 1'b0;
    end

    return 1'b1;
endfunction

always @(negedge clk)
    if (rst_n) begin
        void'(compare("o_we",    Y_WIDTH'(o_we),    Y_WIDTH'(gold_we_ff)));
        void'(compare("o_c_vld", Y_WIDTH'(o_c_vld), Y_WIDTH'(gold_c_vld_ff)));
        void'(compare("o_a_vld", Y_WIDTH'(o_a_vld), Y_WIDTH'(gold_a_vld_ff)));
        void'(compare("o_a",     Y_WIDTH'(o_a),     Y_WIDTH'(gold_a_ff)));

        if (gold_c_vld_ff & gold_b_vld_ff) begin
            void'(compare("o_c", o_c, gold_c_ff));
            c_cnt++;
        end
    end

// stimulus

task automatic send(
    input logic               we,
    input logic               a_vld,
    input logic [X_WIDTH-1:0] a,
    input logic               c_vld,
    input logic [Y_WIDTH-1:0] c
);
    @(posedge clk);
    i_we    <= we;
    i_a_vld <= a_vld;
    i_a     <= a;
    i_c_vld <= c_vld;
    i_c     <= c;
endtask

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;

    @(posedge rst_n);

    // load b, then stream a (slide 19)
    send(1, 1, X_WIDTH'(7),     0, '0);
    send(0, 0, '0,              0, '0);
    send(1, 0, X_WIDTH'(99),    0, '0);  // we w/o vld: b not changed
    send(0, 1, X_WIDTH'(3),     1, Y_WIDTH'(10));
    send(0, 1, X_WIDTH'('1),    1, Y_WIDTH'('1));
    send(0, 0, '0,              0, '0);

    // random
    repeat (N_RAND)
        send($urandom_range(0, 7) == 0,
             $urandom_range(0, 3) != 0,
             X_WIDTH'($urandom),
             $urandom_range(0, 3) != 0,
             Y_WIDTH'({$urandom, $urandom}));

    send(0, 0, '0, 0, '0);
    repeat (3) @(posedge clk);

    if (err_cnt == 0)
        $display("PE matches golden model (%0d o_c checks).", c_cnt);

    $finish;
end

endmodule
