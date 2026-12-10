`timescale 1ns/100ps

module pe_tb;

localparam X_WIDTH = 16;
localparam Y_WIDTH = 2 * X_WIDTH + 2;
localparam N_RAND  = 10000;

logic clk;  initial clk = 0; always #1 clk = ~clk;
logic rst_n;

// dut inst

logic               i_we,    o_we;
logic               i_c_vld, o_c_vld;
logic [Y_WIDTH-1:0] i_c,     o_c;
logic               i_a_vld, o_a_vld;
logic [X_WIDTH-1:0] i_a,     o_a;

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

// reference model (slide 14)

logic               m_we,  m_c_vld, m_a_vld;
logic [Y_WIDTH-1:0] m_c;
logic [X_WIDTH-1:0] m_a, m_b;
bit                 m_b_known = 0;

int n_err   = 0;
int n_c_chk = 0;

always @(posedge clk) begin
    m_a     <= i_a;
    m_a_vld <= i_a_vld;
    m_we    <= i_we;
    m_c_vld <= i_a_vld & i_c_vld;
    m_c     <= Y_WIDTH'(i_a) * Y_WIDTH'(m_b) + i_c;

    if (i_we & i_a_vld) begin
        m_b       <= i_a;
        m_b_known <= 1;
    end
end

task automatic check(input string name, input logic [Y_WIDTH-1:0] dut, input logic [Y_WIDTH-1:0] exp);
    if (dut !== exp) begin
        n_err++;
        if (n_err <= 10)
            $error("t=%0t %s: dut=%0h exp=%0h", $time, name, dut, exp);
    end
endtask

// compare right before each rising edge
always @(negedge clk) if (rst_n) begin
    check("o_a",     Y_WIDTH'(o_a), Y_WIDTH'(m_a));
    check("o_a_vld", Y_WIDTH'(o_a_vld), Y_WIDTH'(m_a_vld));
    check("o_we",    Y_WIDTH'(o_we), Y_WIDTH'(m_we));
    check("o_c_vld", Y_WIDTH'(o_c_vld), Y_WIDTH'(m_c_vld));
    if (m_c_vld && m_b_known) begin
        check("o_c", o_c, m_c);
        n_c_chk++;
    end
end

// stimulus

task automatic drive(input logic we, input logic a_vld, input logic [X_WIDTH-1:0] a,
                     input logic c_vld, input logic [Y_WIDTH-1:0] c);
    @(posedge clk);
    #0.1;
    i_we    = we;
    i_a_vld = a_vld;
    i_a     = a;
    i_c_vld = c_vld;
    i_c     = c;
endtask

initial begin
    $dumpfile("pe.vcd");
    $dumpvars(0, pe_tb);

    {i_we, i_a_vld, i_c_vld} = '0;
    i_a = '0;
    i_c = '0;

    rst_n = 0;
    repeat (3) @(posedge clk);
    rst_n = 1;

    // directed (slide 19): load b, then stream a with partial sums
    drive(1, 1, 16'd7,  0, '0);
    drive(0, 0, '0,     0, '0);
    drive(1, 0, 16'd99, 0, '0);   // we without a_vld must not load b
    drive(0, 1, 16'd3,  1, 34'd10);
    drive(0, 1, 16'hFFFF, 1, 34'h3_FFFF_FFFF);
    drive(0, 0, '0,     0, '0);

    // random
    repeat (N_RAND)
        drive($urandom_range(0, 7) == 0, $urandom_range(0, 3) != 0, X_WIDTH'($urandom),
              $urandom_range(0, 3) != 0, Y_WIDTH'({$urandom, $urandom}));

    drive(0, 0, '0, 0, '0);
    repeat (3) @(posedge clk);

    if (n_err == 0 && n_c_chk > 0)
        $display("PE TEST PASSED (%0d o_c checks)", n_c_chk);
    else
        $display("PE TEST FAILED: %0d errors, %0d o_c checks", n_err, n_c_chk);
    $finish;
end

endmodule
