const std = @import("std");
const constants = @import("constants.zig");
const char_width = constants.char_width;
const char_height = constants.char_height;
const Direction = constants.Direction;

pub const Snake = struct {
    const Self = @This();

    parts: []usize,
    grid_len: usize,
    len: usize,

    pub fn init(alloc: std.mem.Allocator, game_length: usize, init_len: usize) !Self {
        const parts = try alloc.alloc(usize, game_length * char_width * char_height);  // brail chars are 2x4

        for (0..init_len) |value| {
            parts[value] = game_length * char_width + init_len - value;
        }

        return .{
            .parts = parts,
            .grid_len = game_length * char_width,
            .len = init_len
        };
    }

    pub fn crawl(self: *Self, dir: Direction) bool {
        const snake_head = switch (dir) {
            Direction.up => blk: {
                if (self.parts[0] < self.grid_len) return false;
                break :blk self.parts[0] - self.grid_len;
            },
            Direction.down => blk: {
                if (self.parts[0] > self.grid_len * (char_height - 1)) return false;
                break :blk self.parts[0] + self.grid_len;
            },
            Direction.left => blk: {
                if (self.parts[0] % self.grid_len == 0) return false;
                break :blk self.parts[0] - 1;
            },
            Direction.right => blk: {
                if (self.parts[0] % self.grid_len == self.grid_len - 1) return false;
                break :blk self.parts[0] + 1;
            }
        };

        for (1..self.len) |idx| self.parts[self.len - idx] = self.parts[self.len - idx - 1];
        self.parts[0] = snake_head;

        return true;
    }

    pub inline fn head(self: *Self) usize {
        return self.parts[0];
    }

    pub fn grow(self: *Self, direction: Direction) !void {
        self.len += 1;
        _ = self.crawl(direction);
    }

    // definitly lands in my 'horrible design choice' collection
    // because now drawing is O(nk), with n=grid length, k=snake length
    // all of that just to avoid storing the grid
    pub inline fn isSnakeCellXY(self: *Self, x: usize, y: usize) bool {
        return self.isSnakeCell(x + y * self.grid_len);
    }

    pub inline fn isSnakeCell(self: *Self, cell: usize) bool {
        return self.head() == cell or self.isSnakeBody(cell);
    }

    pub fn isSnakeBody(self: *Self, cell: usize) bool {
        for (self.parts[1..self.len]) |part| {
            if (part == cell) return true;
        }
        return false;
    }

};