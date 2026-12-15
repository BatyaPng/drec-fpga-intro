module pe_tb;

localparam A_WIDTH = 16;
localparam C_WIDTH = A_WIDTH + A_WIDTH + 2;
localparam N_RAND  = 10000;

logic clk;  initial clk = 0; always #1 clk = ~clk;

logic rst_n = 0;

logic               i_we    = 0;
logic               i_c_vld = 0;
logic [C_WIDTH-1:0] i_c     = 0;
logic               i_a_vld = 0;
logic [A_WIDTH-1:0] i_a     = 0;

logic               o_we;
logic               o_c_vld;
logic [C_WIDTH-1:0] o_c;
logic               o_a_vld;
logic [A_WIDTH-1:0] o_a;

pe #(
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH)
) u_pe (
    .clk     (clk    ),
    .rst_n   (rst_n  ),

    .i_we    (i_we   ),
    .o_we    (o_we   ),

    .i_c_vld (i_c_vld),
    .i_c     (i_c    ),
    .o_c_vld (o_c_vld),
    .o_c     (o_c    ),

    .i_a_vld (i_a_vld),
    .i_a     (i_a    ),
    .o_a_vld (o_a_vld),
    .o_a     (o_a    )
);

logic               gold_we    = 0;
logic               gold_c_vld = 0;
logic [C_WIDTH-1:0] gold_c     = '0;
logic               gold_a_vld = 0;
logic [A_WIDTH-1:0] gold_a     = '0;
logic [A_WIDTH-1:0] gold_b     = '0;
logic               gold_b_vld = 0;
logic               gold_c_chk = 0;

int err_cnt = 0;
int c_cnt   = 0;

task automatic compare(
    input string              name,
    input logic [C_WIDTH-1:0] dut,
    input logic [C_WIDTH-1:0] golden
);
    if (dut !== golden) begin
        err_cnt++;
        $error("MISMATCH %s: dut=%0h golden=%0h", name, dut, golden);
    end
endtask

task automatic check();
    compare("o_we",    C_WIDTH'(o_we),    C_WIDTH'(gold_we));
    compare("o_c_vld", C_WIDTH'(o_c_vld), C_WIDTH'(gold_c_vld));
    compare("o_a_vld", C_WIDTH'(o_a_vld), C_WIDTH'(gold_a_vld));
    compare("o_a",     C_WIDTH'(o_a),     C_WIDTH'(gold_a));

    if (gold_c_chk) begin
        compare("o_c", o_c, gold_c);
        c_cnt++;
    end
endtask

task automatic send(
    input logic               we,
    input logic               a_vld,
    input logic [A_WIDTH-1:0] a,
    input logic               c_vld,
    input logic [C_WIDTH-1:0] c
);
    @(negedge clk);
    check();

    i_we    = we;
    i_a_vld = a_vld;
    i_a     = a;
    i_c_vld = c_vld;
    i_c     = c;

    gold_we    = we;
    gold_c_vld = a_vld && c_vld;
    gold_c     = C_WIDTH'(a) * C_WIDTH'(gold_b) + c;
    gold_a_vld = a_vld;
    gold_a     = a;
    gold_c_chk = gold_c_vld && gold_b_vld;

    if (we && a_vld) begin
        gold_b     = a;
        gold_b_vld = 1;
    end
endtask

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;

    repeat (4) @(negedge clk);
    rst_n = 1;

    send(1, 1, A_WIDTH'(7),     0, '0);
    send(0, 0, '0,              0, '0);
    send(1, 0, A_WIDTH'(99),    0, '0);
    send(0, 1, A_WIDTH'(3),     1, C_WIDTH'(10));
    send(0, 1, A_WIDTH'('1),    1, C_WIDTH'('1));
    send(0, 0, '0,              0, '0);

    repeat (N_RAND)
        send($urandom_range(0, 7) == 0,
             $urandom_range(0, 3) != 0,
             A_WIDTH'($urandom),
             $urandom_range(0, 3) != 0,
             C_WIDTH'({$urandom, $urandom}));

    send(0, 0, '0, 0, '0);
    repeat (3) @(posedge clk);

    if (err_cnt == 0)
        $display("PE matches golden model (%0d o_c checks).", c_cnt);

    $finish;
end

endmodule
