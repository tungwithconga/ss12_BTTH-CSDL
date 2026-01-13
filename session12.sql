
CREATE DATABASE IF NOT EXISTS session12;
USE session12;

CREATE TABLE Users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE Posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES Users(user_id)
);

CREATE TABLE Comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES Posts(post_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id)
);

CREATE TABLE Friends (
    user_id INT,
    friend_id INT,
    status VARCHAR(20) CHECK (status IN ('pending','accepted')),
    FOREIGN KEY (user_id) REFERENCES Users(user_id),
    FOREIGN KEY (friend_id) REFERENCES Users(user_id)
);

CREATE TABLE Likes (
    user_id INT,
    post_id INT,
    FOREIGN KEY (user_id) REFERENCES Users(user_id),
    FOREIGN KEY (post_id) REFERENCES Posts(post_id)
);

CREATE INDEX idx_users_username ON Users(username);
CREATE INDEX idx_posts_user ON Posts(user_id);
CREATE INDEX idx_posts_user_created ON Posts(user_id, created_at);
CREATE INDEX idx_likes_post ON Likes(post_id);


CREATE VIEW vw_public_users AS
SELECT user_id, username, created_at FROM Users;

CREATE VIEW vw_recent_posts AS
SELECT * FROM Posts
WHERE created_at >= NOW() - INTERVAL 7 DAY;

CREATE VIEW vw_active_users AS
SELECT DISTINCT u.user_id, u.username
FROM Users u
LEFT JOIN Posts p ON u.user_id = p.user_id
LEFT JOIN Comments c ON u.user_id = c.user_id
WHERE p.post_id IS NOT NULL OR c.comment_id IS NOT NULL
WITH CHECK OPTION;

CREATE VIEW vw_post_comments AS
SELECT c.content, u.username, c.created_at
FROM Comments c
JOIN Users u ON c.user_id = u.user_id;

CREATE VIEW vw_post_likes AS
SELECT post_id, COUNT(*) AS total_likes
FROM Likes
GROUP BY post_id;

CREATE VIEW vw_top_posts AS
SELECT p.post_id, p.content, COUNT(l.user_id) AS likes
FROM Posts p
JOIN Likes l ON p.post_id = l.post_id
GROUP BY p.post_id
ORDER BY likes DESC
LIMIT 5;


DELIMITER //

CREATE PROCEDURE sp_create_post(IN p_user_id INT, IN p_content TEXT)
BEGIN
    IF EXISTS (SELECT 1 FROM Users WHERE user_id = p_user_id) THEN
        INSERT INTO Posts(user_id, content) VALUES (p_user_id, p_content);
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User not found';
    END IF;
END//

CREATE PROCEDURE sp_count_posts(IN p_user_id INT, OUT p_total INT)
BEGIN
    SELECT COUNT(*) INTO p_total FROM Posts WHERE user_id = p_user_id;
END//

CREATE PROCEDURE sp_add_friend(IN p_user_id INT, IN p_friend_id INT)
BEGIN
    IF p_user_id = p_friend_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot friend yourself';
    ELSE
        INSERT INTO Friends(user_id, friend_id, status)
        VALUES (p_user_id, p_friend_id, 'pending');
    END IF;
END//

CREATE PROCEDURE sp_suggest_friends(IN p_user_id INT, INOUT p_limit INT)
BEGIN
    SELECT user_id, username
    FROM Users
    WHERE user_id <> p_user_id
    LIMIT p_limit;
END//

CREATE PROCEDURE sp_add_comment(IN p_user_id INT, IN p_post_id INT, IN p_content TEXT)
BEGIN
    DECLARE user_count INT;
    DECLARE post_count INT;

    SELECT COUNT(*) INTO user_count FROM Users WHERE user_id = p_user_id;
    SELECT COUNT(*) INTO post_count FROM Posts WHERE post_id = p_post_id;

    IF user_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User not found';
    ELSEIF post_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Post not found';
    ELSE
        INSERT INTO Comments(user_id, post_id, content)
        VALUES (p_user_id, p_post_id, p_content);
    END IF;
END//

CREATE PROCEDURE sp_like_post(IN p_user_id INT, IN p_post_id INT)
BEGIN
    IF EXISTS (SELECT 1 FROM Likes WHERE user_id = p_user_id AND post_id = p_post_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Already liked';
    ELSE
        INSERT INTO Likes(user_id, post_id) VALUES (p_user_id, p_post_id);
    END IF;
END//

CREATE PROCEDURE sp_search_social(IN p_option INT, IN p_keyword VARCHAR(100))
BEGIN
    IF p_option = 1 THEN
        SELECT * FROM Users WHERE username LIKE CONCAT('%', p_keyword, '%');
    ELSEIF p_option = 2 THEN
        SELECT * FROM Posts WHERE content LIKE CONCAT('%', p_keyword, '%');
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid option';
    END IF;
END//

DELIMITER ;
