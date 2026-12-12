module credit_slice_tb;

localparam WIDTH      = 16;
localparam L          = 4;
localparam S_DEPTH    = 2 * L + 1;
localparam N_TX       = 3000;

logic clk;  initial clk = 0; always #1 clk = ~clk;

logic rst_n = 0;

logic [WIDTH-1:0] i_data = '0;
logic             i_vld  = 0;
logic             o_rdy;

logic [WIDTH-1:0] o_data;
logic             o_vld;
logic             i_rdy  = 0;

credit_slice #(
    .DWIDTH  (WIDTH  ),
    .L       (L      ),
    .S_DEPTH (S_DEPTH)
) u_credit_slice (
    .clk    (clk   ),
    .rst_n  (rst_n ),

    .i_data (i_data),
    .i_vld  (i_vld ),
    .o_rdy  (o_rdy ),

    .o_data (o_data),
    .o_vld  (o_vld ),
    .i_rdy  (i_rdy )
);

logic [WIDTH-1:0] gold_q [$];

int err_cnt = 0;
int rx_cnt  = 0;

task automatic send(input logic [WIDTH-1:0] data);
    if ($urandom_range(0, 3) == 0) begin
        i_vld = 0;
        @(negedge clk);
    end

    i_vld  = 1;
    i_data = data;
    gold_q.push_back(data);

    while (!o_rdy)
        @(negedge clk);

    @(negedge clk);
    i_vld = 0;
endtask

task automatic backpressure();
    i_rdy = $urandom_range(0, 1);
endtask

task automatic compare();
    logic [WIDTH-1:0] gold;

    @(negedge clk);
    backpressure();

    if (o_vld && i_rdy) begin
        gold = gold_q.pop_front();

        if (o_data !== gold) begin
            err_cnt++;
            $error("MISMATCH #%0d: dut=%0h golden=%0h", rx_cnt, o_data, gold);
        end
        rx_cnt++;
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

    for (int t = 0; t < N_TX; t++)
        send(WIDTH'($urandom));

    while (gold_q.size() != 0)
        @(negedge clk);

    if (err_cnt == 0)
        $display("CREDIT_SLICE passes (%0d transfers).", rx_cnt);

    $finish;
end

endmodule
