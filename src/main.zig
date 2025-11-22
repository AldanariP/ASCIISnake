const std = @import("std");
const builtin = @import("builtin");

const clap = @import("clap");

const mibu = @import("mibu");
const events = mibu.events;
const term = mibu.term;

const constants = @import("constants.zig");
const char_width = constants.char_width;
const char_height = constants.char_height;
const u21_u8_conv = constants.u21_u8_conv;
const Direction = constants.Direction;

const snake_module = @import("snake.zig");
const Snake = snake_module.Snake;

pub fn main() !void {
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    const alloc = arena.allocator();
    
    // Args processing
    const params = comptime clap.parseParamsComptime(
        \\-h, --help            Display this message
        \\-s, --size <usize>    The game size in characters, each characters being two cells wide, multiply by two to get the grid length
        \\-l, --length <usize>  The initial length of the snake, in cells
        \\
    );

    var diag = clap.Diagnostic{};
    var res = clap.parse(clap.Help, &params, clap.parsers.default, .{
        .diagnostic = &diag,
        .allocator = alloc
    }) catch |err| {
        try diag.reportToFile(.stderr(), err);
        return err;
    };
    defer res.deinit();

    if (res.args.help != 0) return clap.helpToFile(.stdout(), clap.Help, &params, .{});
    const game_length = res.args.size orelse 10;
    const snake_length = res.args.length orelse 4;

    // IO Setup
    const grid_length: usize = game_length * u21_u8_conv;
    const ui_size: usize = 2;
    const stdout_buffer = try alloc.alloc(u8, grid_length + ui_size);

    var stdout_file = std.fs.File.stdout();
    var stdout_writer = stdout_file.writer(stdout_buffer);
    const stdout = &stdout_writer.interface;

    const stdin_file = std.fs.File.stdin();

    // Terminal Setup
    var r_term = try term.enableRawMode(stdin_file.handle);
    try mibu.cursor.hide(stdout);

    // Game Setup
    var game_buf = try alloc.alloc(u21, game_length + ui_size);

    var snake = try Snake.init(alloc, game_length, snake_length);
    var direction = Direction.right;

    var prng = std.Random.DefaultPrng.init(blk: {
        var seed: u64 = undefined;
        try std.posix.getrandom(std.mem.asBytes(&seed));
        break :blk seed;
    });
    const rand = prng.random();
    var apple = randPosition(rand, &snake, game_length);

    // Wait for user to start the game
    try stdout.writeAll("Snake: Press any key to start !\r");
    var ev = try mibu.events.next(stdin_file);
    while (ev != .key) ev = try mibu.events.next(stdin_file);
    try mibu.clear.entireLine(stdout);

    // initial render
    @memset(game_buf[1..game_buf.len - 1], 0x2800);
    game_buf[0] = 0x2592;
    game_buf[game_buf.len - 1] = 0x2592;

    drawGame(&snake, apple, game_buf, game_length);
    try printGame(game_buf, stdout);

    // Game Loop
    while (true) {
        // Input processing
        const event = try mibu.events.nextWithTimeout(stdin_file, 1000);

        direction = blk: {
            const new = processInput(event, direction) catch |err| switch (err) {
                error.GameStop => break,  // You quitted the game
                else => return err
            };
            if (new) |new_direction| break :blk new_direction;
            break :blk direction;
        };

        // Game Logic
        const inBound = snake.crawl(direction);
        if (!inBound) break;  // You bonked a wall !

        if (snake.isSnakeBody(snake.head())) break;  // You bonked yourself XD

        if (snake.head() == apple) {
            try snake.grow(direction);
            if (snake.len == game_length * char_width * char_height) break; // You won !!
            apple = randPosition(rand, &snake, game_length);
        }

        // rendering
        drawGame(&snake, apple, game_buf, game_length);
        try printGame(game_buf, stdout);
    }

    // game exit
    if (snake.len == game_length * char_width * char_height) {
        try stdout.print("\r\nYou won !\r\nScore: {}\r\nPress any key to quit", .{snake.len});
    } else {
        try stdout.print("\r\nYou lost\r\nScore: {}\r\nPress any key to quit", .{snake.len});
    }
    ev = try mibu.events.next(stdin_file);
    while (ev != .key) ev = try mibu.events.next(stdin_file);

    try mibu.cursor.show(stdout);
    try r_term.disableRawMode();
    try stdout.flush();
}

fn processInput(event: events.Event, direction: Direction) !?Direction {
    return switch (event) {
        .key => |k| switch (k.code) {
            .char => |char| switch (char) {
                'a', 'h' => if (direction != Direction.right) Direction.left else null,
                's', 'j' => if (direction != Direction.up) Direction.down else null,
                'w', 'k' => if (direction != Direction.down) Direction.up else null,
                'd', 'l' => if (direction != Direction.left) Direction.right else null,
                'q' => error.GameStop,
                'c' => if (k.mods.ctrl) error.GameStop else null,
                else => null
            },
            .left => if (direction != Direction.right) Direction.left else null,
            .down => if (direction != Direction.up) Direction.down else null,
            .up => if (direction != Direction.down) Direction.up else null,
            .right => if (direction != Direction.left) Direction.right else null,
            else => null
        },
        else => null
    };
}

fn randPosition(rand: std.Random, snake: *Snake, game_length: usize) usize {
    var pos = rand.uintAtMost(usize, game_length * char_width * char_height);
    while (snake.isSnakeCell(pos)) { // FIXME search instead of retry
        pos = rand.uintAtMost(usize, game_length * char_width * char_height);
    }
    return pos;
}

fn drawGame(snake: *Snake, apple: usize, utf8_buf: []u21, game_length: usize) void {
    var w: usize = 0;
    var i: usize = 1;
    while (w < game_length * char_width) : ({
        w += char_width;
        i += 1;
    }) {
        var n: u21 = 0;
        inline for (.{
            .{ w,     0 },
            .{ w,     1 },
            .{ w,     2 },
            .{ w + 1, 0 },
            .{ w + 1, 1 },
            .{ w + 1, 2 },
            .{ w,     3 },
            .{ w + 1, 3 },
        }, 0..) |cell, shift| {
            const x, const y = cell;
            const is_apple = apple == x + y * game_length * char_width;
            const occupied = snake.isSnakeCellXY(x, y) or is_apple;
            n |= @as(u21, @intFromBool(occupied)) << shift;
        }
        utf8_buf[i] = 0x2800 + n;
    }
}

fn printGame(utf8_buf: []const u21, writer: *std.Io.Writer) !void {
    var buf: [u21_u8_conv]u8 = undefined;
    for (utf8_buf) |char| {
        const len = try std.unicode.utf8Encode(char, &buf);
        _ = try writer.write(buf[0..len]);
    }
    try writer.writeByte('\r');
    try writer.flush();
}
