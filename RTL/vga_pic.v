`timescale 1ns / 1ns

module vga_pic(
    input  wire        vga_clk,
    input  wire        sys_rst_n,
    input  wire [9:0]  pix_x,       // vga_ctrl 的像素坐标，有效区 1..640，消隐期 10'h3ff
    input  wire [9:0]  pix_y,       // 有效区 0..479，消隐期 10'h3ff
    input  wire        key_up,
    input  wire        key_down,
    input  wire        key_left,
    input  wire        key_right,
    output wire [15:0] pix_data
);

    //------------------------------------------------------------------
    // 坐标：vga_ctrl 里 pix_data 比 pix_x 晚一拍送到 rgb，
    //       所以有效显示区对应的 pix_x 是 1..640，这里减 1 还原成 0..639
    //------------------------------------------------------------------
    wire [9:0] px = pix_x - 10'd1;
    wire [9:0] py = pix_y;

    // key_ctrl 输出的是单周期脉冲，任意一个按键按下就进入 / 返回对应状态
    wire key_any = key_up | key_down | key_left | key_right;

    //------------------------------------------------------------------
    // 模块间连线
    //------------------------------------------------------------------
    wire [2:0]  screen_state;       // game_fsm -> player_ctrl / item_collect / slime
    wire        map_on;             // game_fsm -> player_ctrl / item_collect / slime
    wire        map_select;         // game_fsm -> maze_maps
    wire [2:0]  obj_select;         // game_fsm -> color_renderer
    wire        color_bit;          // game_fsm -> color_renderer

    wire [9:0] player_x;           // player_ctrl -> game_fsm / item_collect / slime
    wire [9:0] player_y;
    wire [9:0] check_x;            // player_ctrl -> maze_maps（候选位置）
    wire [9:0] check_y;
    wire        can_move;           // maze_maps   -> player_ctrl

    wire        wall_bit;           // maze_maps    -> game_fsm
    wire        diamond_bit;        // item_collect -> game_fsm
    wire        all_collected;      // item_collect -> game_fsm
    //wire        in_slime;           // slime        -> game_fsm
    wire        slime_bit;          // slime        -> game_fsm
    wire        slime_caught;       // slime        -> game_fsm

    // player_ctrl 用 16bit，game_fsm / item_collect 的端口是 10bit
    //wire [9:0]  player_x_10 = player_x[9:0];
    //wire [9:0]  player_y_10 = player_y[9:0];


    //------------------------------------------------------------------
    // 游戏状态机：决定当前画面、对象类型和颜色
    //------------------------------------------------------------------
    game_fsm u_game_fsm (
        .vga_clk       (vga_clk),
        .sys_rst_n     (sys_rst_n),
        .key_any       (key_any),
        .pix_x         (px),
        .pix_y         (py),
        .player_x      (player_x),
        .player_y      (player_y),
        .wall_bit      (wall_bit),
        .diamond_bit   (diamond_bit),
        .slime_bit     (slime_bit),
        .slime_caught  (slime_caught),
        .all_collected (all_collected),
        .screen_state  (screen_state),
        .map_on        (map_on),
        .map_select    (map_select),
        .obj_select    (obj_select),
        .color_bit     (color_bit)
    );

    //------------------------------------------------------------------
    // 人物移动：check_x / check_y 是候选位置，送进 maze_maps 判墙
    //------------------------------------------------------------------
    player_ctrl u_player_ctrl (
        .vga_clk      (vga_clk),
        .sys_rst_n    (sys_rst_n),
        .screen_state (screen_state),
        .map_on       (map_on),
        .key_up       (key_up),
        .key_down     (key_down),
        .key_left     (key_left),
        .key_right    (key_right),
        .can_move     (can_move),
        .player_x     (player_x),
        .player_y     (player_y),
        .check_x      (check_x),
        .check_y      (check_y)
    );

    //------------------------------------------------------------------
    // 地图：既输出当前像素的墙（给 game_fsm 画图），
    //       也输出候选位置能否通行（给 player_ctrl 移动）
    //------------------------------------------------------------------
    maze_maps u_maze_maps (
        .pix_x      (px),
        .pix_y      (py),
        .check_x    (check_x[9:0]),
        .check_y    (check_y[9:0]),
        .map_select (map_select),
        .wall_bit   (wall_bit),
        .can_move   (can_move)
    );

    //------------------------------------------------------------------
    // 钻石（第二关道具）
    //------------------------------------------------------------------
    item_collect u_item_collect (
        .vga_clk       (vga_clk),
        .sys_rst_n     (sys_rst_n),
        .screen_state  (screen_state),
        .map_on        (map_on),
        .player_x      (player_x),
        .player_y      (player_y),
        .pix_x         (px),
        .pix_y         (py),
        .diamond_bit   (diamond_bit),
        .all_collected (all_collected)
    );

    //------------------------------------------------------------------
    // 史莱姆（第二关敌人）
    //------------------------------------------------------------------
    slime u_slime (
        .vga_clk      (vga_clk),
        .sys_rst_n    (sys_rst_n),
        .screen_state (screen_state),
        .map_on       (map_on),
        .player_x     (player_x),
        .player_y     (player_y),
        .pix_x        (px),
        .pix_y        (py),
        //.in_slime     (in_slime),
        .slime_bit    (slime_bit),
        .slime_caught (slime_caught)
    );

    //------------------------------------------------------------------
    // 颜色：把 game_fsm 选出的对象 + 点阵位翻译成 RGB565
    //------------------------------------------------------------------
    color_renderer u_color_renderer (
        .obj_select (obj_select),
        .color_bit  (color_bit),
        .rgb        (pix_data)
    );

endmodule
