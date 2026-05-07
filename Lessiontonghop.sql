-- 1. KHỞI TẠO CƠ SỞ DỮ LIỆU
DROP DATABASE IF EXISTS SocialNetwork;
CREATE DATABASE SocialNetwork;
USE SocialNetwork;

-- 2. CẤU TRÚC CÁC BẢNG (Yêu cầu kỹ thuật: ON DELETE CASCADE)
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    content TEXT,
    is_deleted BOOLEAN DEFAULT FALSE, -- Cột nâng cao: Bảo mật dữ liệu (Xóa mềm)
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

CREATE TABLE likes (
    like_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    post_id INT,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE
);

CREATE TABLE comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    post_id INT,
    content TEXT,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE
);

CREATE TABLE friends (
    user_id INT,
    friend_id INT,
    status ENUM('pending', 'accepted') DEFAULT 'pending',
    PRIMARY KEY (user_id, friend_id),
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (friend_id) REFERENCES users(user_id) ON DELETE CASCADE
);

-- 3. THIẾT LẬP CHỈ MỤC (Index)
CREATE INDEX idx_posts_created_at ON posts(created_at);

-- 4. TRIỂN KHAI CÁC KHUNG NHÌN (View)

-- Chức năng 1: Hiển thị Hồ sơ người dùng an toàn
CREATE VIEW view_user_info AS
SELECT user_id, username, email, created_at
FROM users;

-- Chức năng 2 & Nâng cao: Báo cáo Thống kê tương tác (Lọc bài viết chưa xóa)
CREATE VIEW view_post_statistics AS
SELECT 
    p.post_id,
    p.content,
    u.username AS author,
    COUNT(DISTINCT l.like_id) AS total_likes,
    COUNT(DISTINCT c.comment_id) AS total_comments
FROM posts p
JOIN users u ON p.user_id = u.user_id
LEFT JOIN likes l ON p.post_id = l.post_id
LEFT JOIN comments c ON p.post_id = c.post_id
WHERE p.is_deleted = FALSE -- Logic cập nhật từ phần mở rộng
GROUP BY p.post_id;

-- 5. TRIỂN KHAI THỦ TỤC (Stored Procedure)

-- Chức năng 3: Xử lý Đăng ký tài khoản
DELIMITER //
CREATE PROCEDURE sp_add_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
    IF EXISTS (SELECT 1 FROM users WHERE email = p_email) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Email đã được sử dụng';
    ELSE
        INSERT INTO users (username, password, email) 
        VALUES (p_username, p_password, p_email);
    END IF;
END //

-- Chức năng 4: Đăng bài viết & Điều hướng (Lấy ID vừa tạo)
CREATE PROCEDURE sp_create_post(
    IN p_user_id INT,
    IN p_content TEXT,
    OUT p_new_post_id INT
)
BEGIN
    INSERT INTO posts (user_id, content) VALUES (p_user_id, p_content);
    SET p_new_post_id = LAST_INSERT_ID();
END //

-- Chức năng 5: Danh sách Bạn bè phân trang
CREATE PROCEDURE sp_get_friends(
    IN p_user_id INT,
    IN p_limit INT,
    IN p_offset INT
)
BEGIN
    SELECT u.user_id, u.username, u.email
    FROM friends f
    JOIN users u ON f.friend_id = u.user_id
    WHERE f.user_id = p_user_id AND f.status = 'accepted'
    LIMIT p_limit OFFSET p_offset;
END //
DELIMITER ;

-- 6. DỮ LIỆU GIẢ LẬP (Mock Data)
-- Tạo người dùng
CALL sp_add_user('NguyenVanA', 'hash_pass_1', 'a@gmail.com');
CALL sp_add_user('TranThiB', 'hash_pass_2', 'b@gmail.com');
CALL sp_add_user('LeVanC', 'hash_pass_3', 'c@gmail.com');

-- Đăng bài viết (Sử dụng biến để lưu ID bài viết mới)
CALL sp_create_post(1, 'Học SQL tại trường rất thú vị!', @post_id_1);
CALL sp_create_post(2, 'Chia sẻ tài liệu học Web Development.', @post_id_2);
CALL sp_create_post(3, 'Cuối tuần này có ai đi workshop không?', @post_id_3);

-- Tương tác (Like và Bình luận)
INSERT INTO likes (user_id, post_id) VALUES (2, 1), (3, 1), (1, 2);
INSERT INTO comments (user_id, post_id, content) VALUES (2, 1, 'Đúng vậy bạn ơi!'), (1, 3, 'Cho mình đăng ký với.');

-- Kết bạn
INSERT INTO friends (user_id, friend_id, status) VALUES (1, 2, 'accepted'), (1, 3, 'accepted');

-- 7. KIỂM TRA KẾT QUẢ
SELECT 'Dữ liệu hồ sơ an toàn:' AS '';
SELECT * FROM view_user_info;

SELECT 'Thống kê tương tác bài viết:' AS '';
SELECT * FROM view_post_statistics;

SELECT 'Danh sách bạn bè của NguyenVanA (Phân trang):' AS '';
CALL sp_get_friends(1, 10, 0);