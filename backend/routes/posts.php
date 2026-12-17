<?php
// =============================================================
//  Posts (Facebook-style, the former announcements) – SPEC section 5 "Posts"
//  Coordinators publish posts (text, optional title + image, audience, pin).
//  Everyone who can see a post can react (like | love | care, max ONE per user)
//  and comment. Students and companies follow coordinators.
//  Table interactions: type like|love|care|comment (post_id) or follow (coordinator_id).
// =============================================================

/** @var Router $router */

const POST_AUDIENCES = ['all', 'students', 'companies'];
const POST_TEXT_MAX = 5000;
const COMMENT_TEXT_MAX = 1000;
const REACTION_NOTICE_TITLE = 'New reactions on your post';

function post_row(int $id): array
{
    $p = db_one('SELECT * FROM posts WHERE id = ?', [$id]);
    if (!$p) fail(404, 'Post not found');
    return $p;
}

/** The post, or 404 / 403 when it is not for the caller's audience. */
function visible_post(array $caller, int $id): array
{
    $p = post_row($id);
    if (!in_array($p['audience'], audience_of($caller), true)) fail(403, 'This post is not for you');
    return $p;
}

/** The post when the caller is the coordinator who wrote it (edit / pin / delete / image), else 403. */
function own_post(array $caller, int $id): array
{
    $p = post_row($id);
    if ((int) $p['coordinator_id'] !== $caller['id']) fail(403, 'Only the coordinator who wrote this post can change it');
    return $p;
}

/** Validates the post keys present in the body; returns column => value. */
function post_fields(): array
{
    $f = [];
    if (has('text')) {
        if (str('text') === '') fail(422, 'Please write something');
        if (mb_strlen(str('text')) > POST_TEXT_MAX) fail(422, 'A post can be at most ' . POST_TEXT_MAX . ' characters');
        $f['body'] = str('text');
    }
    if (has('title')) {
        if (mb_strlen(str('title')) > 150) fail(422, 'title must be at most 150 characters');
        $f['title'] = str_or_null('title');
    }
    if (has('audience')) {
        if (!in_array(str('audience'), POST_AUDIENCES, true)) fail(422, 'audience must be all, students or companies');
        $f['audience'] = str('audience');
    }
    if (has('pinned')) $f['is_pinned'] = flag_value(input()['pinned']);
    return $f;
}

/** Page of posts the caller can see; pinned first, then newest. Optional coordinator filter. */
function posts_page(array $caller, int $page, int $perPage, ?int $coordinatorId = null): array
{
    $aud = audience_of($caller);
    $where = 'audience IN (' . implode(',', array_fill(0, count($aud), '?')) . ')';
    $args = $aud;
    if ($coordinatorId !== null) {
        $where .= ' AND coordinator_id = ?';
        $args[] = $coordinatorId;
    }
    $total = (int) db_value("SELECT COUNT(*) FROM posts WHERE $where", $args);
    $offset = ($page - 1) * $perPage;
    $rows = db_all("SELECT * FROM posts WHERE $where ORDER BY is_pinned DESC, created_at DESC, id DESC LIMIT $perPage OFFSET $offset", $args);
    return [
        'items' => posts_json($rows, $caller),
        'page' => $page,
        'per_page' => $perPage,
        'total' => $total,
        'has_more' => $offset + count($rows) < $total,
    ];
}

function page_args(): array
{
    $page = query('page') === '' ? 1 : int_value(query('page'), 'page', 1);
    $per = query('per_page') === '' ? 10 : int_value(query('per_page'), 'per_page', 1, 50);
    return [$page, $per];
}

/** Followers of a coordinator inside an audience (not blocked): [['student', 3], ['company', 1], ...]. */
function followers_in_audience(int $coordinatorId, string $audience): array
{
    $out = [];
    if ($audience !== 'companies') {
        foreach (db_all("SELECT i.user_id FROM interactions i JOIN students s ON s.id = i.user_id
                         WHERE i.type = 'follow' AND i.coordinator_id = ? AND i.user_type = 'student' AND s.status <> 'blocked'",
            [$coordinatorId]) as $r) {
            $out[] = ['student', (int) $r['user_id']];
        }
    }
    if ($audience !== 'students') {
        foreach (db_all("SELECT i.user_id FROM interactions i JOIN companies c ON c.id = i.user_id
                         WHERE i.type = 'follow' AND i.coordinator_id = ? AND i.user_type = 'company' AND c.status <> 'blocked'",
            [$coordinatorId]) as $r) {
            $out[] = ['company', (int) $r['user_id']];
        }
    }
    return $out;
}

function excerpt(string $text, int $max = 120): string
{
    $t = trim(preg_replace('/\s+/', ' ', $text));
    return mb_strlen($t) > $max ? mb_substr($t, 0, $max - 1) . '…' : $t;
}

/**
 * Reactions are grouped into ONE unread notification per post for its coordinator
 * ("Hodan and 3 others reacted to your post"): updated in place instead of a new row per reaction.
 */
function notify_reaction(array $post, array $caller): void
{
    $owner = (int) $post['coordinator_id'];
    if ($caller['type'] === 'coordinator' && $caller['id'] === $owner) return;   // own reaction
    $others = (int) db_value(
        "SELECT COUNT(*) FROM interactions WHERE post_id = ? AND type IN ('like','love','care')
           AND NOT (user_type = ? AND user_id = ?) AND NOT (user_type = 'coordinator' AND user_id = ?)",
        [(int) $post['id'], $caller['type'], $caller['id'], $owner]
    );
    $name = person_json($caller['type'], $caller['id'])['name'];
    $msg = $others > 0
        ? "$name and $others " . ($others === 1 ? 'other' : 'others') . ' reacted to your post'
        : "$name reacted to your post";
    $msg .= ': "' . excerpt($post['body'], 60) . '"';
    $open = db_value(
        "SELECT id FROM notifications WHERE user_type = 'coordinator' AND user_id = ? AND type = 'post' AND ref_id = ? AND title = ? AND is_read = 0
         ORDER BY id DESC LIMIT 1",
        [$owner, (int) $post['id'], REACTION_NOTICE_TITLE]
    );
    if ($open) {
        db_query('UPDATE notifications SET message = ?, created_at = NOW() WHERE id = ?', [$msg, (int) $open]);
    } else {
        notify('coordinator', $owner, REACTION_NOTICE_TITLE, $msg, 'post', (int) $post['id']);
    }
}

function comment_row(int $id): array
{
    $c = db_one("SELECT * FROM interactions WHERE id = ? AND type = 'comment'", [$id]);
    if (!$c) fail(404, 'Comment not found');
    return $c;
}

// ---------------------------------------------------------------
//  Feed
// ---------------------------------------------------------------

// GET /posts?page=&per_page=&coordinator_id=   (caller's audience; pinned first, then newest)
$router->get('/posts', function () {
    $c = auth();
    [$page, $per] = page_args();
    $cid = query('coordinator_id') === '' ? null : int_value(query('coordinator_id'), 'coordinator_id', 1);
    json_response(posts_page($c, $page, $per, $cid));
});

// GET /posts/{id}
$router->get('/posts/{id}', function ($p) {
    $c = auth();
    json_response(post_json(visible_post($c, $p['id']), $c));
});

// POST /posts {text, title?, audience?, pinned?}   (coordinator) → followers in the audience are notified
$router->post('/posts', function () {
    $c = auth(['coordinator']);
    if (!has('text') || str('text') === '') fail(422, 'Please write something');
    $f = post_fields() + ['title' => null, 'audience' => 'all', 'is_pinned' => 0];
    $id = db_tx(function () use ($c, $f) {
        db_query(
            'INSERT INTO posts (coordinator_id, title, body, audience, is_pinned, created_at, updated_at) VALUES (?,?,?,?,?,NOW(),NOW())',
            [$c['id'], $f['title'], $f['body'], $f['audience'], $f['is_pinned']]
        );
        $id = db_insert_id();
        $name = $c['row']['full_name'];
        foreach (followers_in_audience($c['id'], $f['audience']) as [$type, $uid]) {
            notify($type, $uid, "New post from $name", excerpt($f['title'] ? $f['title'] . ' – ' . $f['body'] : $f['body']), 'post', $id);
        }
        return $id;
    });
    json_created(post_json(post_row($id), $c), 'Post published');
});

// PUT /posts/{id} {text?, title?, audience?, pinned?}   (the post's coordinator)
$router->put('/posts/{id}', function ($p) {
    $c = auth(['coordinator']);
    $post = own_post($c, $p['id']);
    $f = post_fields();
    if (!$f) fail(422, 'Nothing to update: send text, title, audience or pinned');
    $sets = implode(', ', array_map(fn($k) => "$k = ?", array_keys($f)));   // keys come from post_fields()
    $stamp = array_keys($f) === ['is_pinned'] ? 'updated_at = updated_at' : 'updated_at = NOW()';   // pin only ≠ edited
    db_query("UPDATE posts SET $sets, $stamp WHERE id = ?", [...array_values($f), (int) $post['id']]);
    json_response(post_json(post_row((int) $post['id']), $c), 'Post updated');
});

// POST /posts/{id}/pin   (the post's coordinator; toggles; does not change "edited")
$router->post('/posts/{id}/pin', function ($p) {
    $c = auth(['coordinator']);
    $post = own_post($c, $p['id']);
    $pinned = (int) $post['is_pinned'] === 1 ? 0 : 1;
    db_query('UPDATE posts SET is_pinned = ?, updated_at = updated_at WHERE id = ?', [$pinned, (int) $post['id']]);
    json_response(post_json(post_row((int) $post['id']), $c), $pinned ? 'Post pinned to the top' : 'Post unpinned');
});

// DELETE /posts/{id}   (the post's coordinator; its reactions + comments go with it, ON DELETE CASCADE)
$router->delete('/posts/{id}', function ($p) {
    $c = auth(['coordinator']);
    $post = own_post($c, $p['id']);
    db_query('DELETE FROM posts WHERE id = ?', [(int) $post['id']]);
    delete_upload($post['image']);
    json_response(null, 'Post deleted');
});

// ---------------------------------------------------------------
//  Reactions
// ---------------------------------------------------------------

// POST /posts/{id}/react {type: like|love|care}   same type again = remove, other type = replace
$router->post('/posts/{id}/react', function ($p) {
    $c = auth();
    $type = str('type');
    if (!in_array($type, REACTIONS, true)) fail(422, 'type must be like, love or care');
    $msg = db_tx(function () use ($c, $p, $type) {
        $post = db_one('SELECT * FROM posts WHERE id = ? FOR UPDATE', [$p['id']]);   // serialises reactions on this post
        if (!$post) fail(404, 'Post not found');
        if (!in_array($post['audience'], audience_of($c), true)) fail(403, 'This post is not for you');
        $mine = db_all("SELECT id, type FROM interactions WHERE post_id = ? AND user_type = ? AND user_id = ? AND type IN ('like','love','care')",
            [(int) $post['id'], $c['type'], $c['id']]);
        $same = $mine && count($mine) === 1 && $mine[0]['type'] === $type;
        if ($mine) {
            db_query("DELETE FROM interactions WHERE post_id = ? AND user_type = ? AND user_id = ? AND type IN ('like','love','care')",
                [(int) $post['id'], $c['type'], $c['id']]);
        }
        if ($same) return 'Reaction removed';
        db_query('INSERT INTO interactions (type, user_type, user_id, post_id, created_at, updated_at) VALUES (?,?,?,?,NOW(),NOW())',
            [$type, $c['type'], $c['id'], (int) $post['id']]);
        notify_reaction($post, $c);
        return $mine ? 'Reaction changed' : 'Reaction added';
    });
    json_response(post_json(post_row($p['id']), $c), $msg);
});

// GET /posts/{id}/reactions   → {reactions: {like, love, care}, total, items: [{id, type, user, created_at}]}
$router->get('/posts/{id}/reactions', function ($p) {
    $c = auth();
    $post = visible_post($c, $p['id']);
    $rows = db_all("SELECT * FROM interactions WHERE post_id = ? AND type IN ('like','love','care') ORDER BY created_at DESC, id DESC",
        [(int) $post['id']]);
    $counts = array_fill_keys(REACTIONS, 0);
    $items = [];
    foreach ($rows as $r) {
        $counts[$r['type']]++;
        $items[] = ['id' => (int) $r['id'], 'type' => $r['type'], 'user' => person_json($r['user_type'], (int) $r['user_id']),
            'created_at' => $r['created_at']];
    }
    json_response(['reactions' => $counts, 'total' => count($rows), 'items' => $items]);
});

// ---------------------------------------------------------------
//  Comments
// ---------------------------------------------------------------

// GET /posts/{id}/comments   (oldest first)
$router->get('/posts/{id}/comments', function ($p) {
    $c = auth();
    $post = visible_post($c, $p['id']);
    $rows = db_all("SELECT * FROM interactions WHERE post_id = ? AND type = 'comment' ORDER BY created_at ASC, id ASC", [(int) $post['id']]);
    json_response(array_map(fn($r) => comment_json($r, $c, (int) $post['coordinator_id']), $rows));
});

// POST /posts/{id}/comments {text}   (anyone who can see the post) → the post's coordinator is notified
$router->post('/posts/{id}/comments', function ($p) {
    $c = auth();
    $post = visible_post($c, $p['id']);
    require_fields(['text']);
    if (mb_strlen(str('text')) > COMMENT_TEXT_MAX) fail(422, 'A comment can be at most ' . COMMENT_TEXT_MAX . ' characters');
    $id = db_tx(function () use ($c, $post) {
        db_query("INSERT INTO interactions (type, user_type, user_id, post_id, comment_text, created_at, updated_at) VALUES ('comment',?,?,?,?,NOW(),NOW())",
            [$c['type'], $c['id'], (int) $post['id'], str('text')]);
        $id = db_insert_id();
        $owner = (int) $post['coordinator_id'];
        if (!($c['type'] === 'coordinator' && $c['id'] === $owner)) {
            $name = person_json($c['type'], $c['id'])['name'];
            notify('coordinator', $owner, 'New comment on your post', "$name: " . excerpt(str('text'), 100), 'post', (int) $post['id']);
        }
        return $id;
    });
    json_created(comment_json(comment_row($id), $c, (int) $post['coordinator_id']), 'Comment added');
});

// PUT /comments/{id} {text}   (author only)
$router->put('/comments/{id}', function ($p) {
    $c = auth();
    $cm = comment_row($p['id']);
    if ($cm['user_type'] !== $c['type'] || (int) $cm['user_id'] !== $c['id']) fail(403, 'You can only edit your own comments');
    require_fields(['text']);
    if (mb_strlen(str('text')) > COMMENT_TEXT_MAX) fail(422, 'A comment can be at most ' . COMMENT_TEXT_MAX . ' characters');
    db_query('UPDATE interactions SET comment_text = ?, updated_at = NOW() WHERE id = ?', [str('text'), (int) $cm['id']]);
    $post = post_row((int) $cm['post_id']);
    json_response(comment_json(comment_row((int) $cm['id']), $c, (int) $post['coordinator_id']), 'Comment updated');
});

// DELETE /comments/{id}   (author, or the coordinator who owns the post)
$router->delete('/comments/{id}', function ($p) {
    $c = auth();
    $cm = comment_row($p['id']);
    $post = post_row((int) $cm['post_id']);
    $mine = $cm['user_type'] === $c['type'] && (int) $cm['user_id'] === $c['id'];
    $postOwner = $c['type'] === 'coordinator' && (int) $post['coordinator_id'] === $c['id'];
    if (!$mine && !$postOwner) fail(403, 'You can only delete your own comments');
    db_query('DELETE FROM interactions WHERE id = ?', [(int) $cm['id']]);
    json_response(null, 'Comment deleted');
});

// ---------------------------------------------------------------
//  Coordinator public profile + follow
// ---------------------------------------------------------------

function active_coordinator(int $id): array
{
    $k = db_one("SELECT * FROM coordinators WHERE id = ? AND status = 'active'", [$id]);
    if (!$k) fail(404, 'Coordinator not found');
    return $k;
}

function follower_count(int $coordinatorId): int
{
    return (int) db_value("SELECT COUNT(*) FROM interactions WHERE type = 'follow' AND coordinator_id = ?", [$coordinatorId]);
}

function is_following(array $caller, int $coordinatorId): bool
{
    if ($caller['type'] === 'coordinator') return false;
    return db_value("SELECT id FROM interactions WHERE type = 'follow' AND coordinator_id = ? AND user_type = ? AND user_id = ?",
        [$coordinatorId, $caller['type'], $caller['id']]) !== null;
}

// GET /coordinators/{id}/public?per_page=   (any role) → profile + first page of posts the caller can see
$router->get('/coordinators/{id}/public', function ($p) {
    $c = auth();
    $k = active_coordinator($p['id']);
    [, $per] = page_args();
    $posts = posts_page($c, 1, $per, (int) $k['id']);
    json_response(add_urls([
        'id' => (int) $k['id'],
        'full_name' => $k['full_name'],
        'position' => $k['position'],
        'bio' => $k['bio'] ?? null,
        'photo' => $k['photo'],
        'cover_photo' => $k['cover_photo'],
        'cover_url' => media_url($k['cover_photo']),
        'verified' => true,
        'follower_count' => follower_count((int) $k['id']),
        'post_count' => $posts['total'],
        'is_following' => is_following($c, (int) $k['id']),
        'is_me' => $c['type'] === 'coordinator' && $c['id'] === (int) $k['id'],
        'can_follow' => $c['type'] !== 'coordinator',
        'posts' => $posts['items'],
        'has_more_posts' => $posts['has_more'],
        'created_at' => $k['created_at'],
    ]));
});

// POST /coordinators/{id}/follow   (student | company; toggles) → {coordinator_id, is_following, follower_count}
$router->post('/coordinators/{id}/follow', function ($p) {
    $c = auth(['student', 'company']);
    $k = active_coordinator($p['id']);
    $kid = (int) $k['id'];
    $now = db_tx(function () use ($c, $kid) {
        db_one('SELECT id FROM coordinators WHERE id = ? FOR UPDATE', [$kid]);   // serialises follow toggles
        $rows = db_all("SELECT id FROM interactions WHERE type = 'follow' AND coordinator_id = ? AND user_type = ? AND user_id = ?",
            [$kid, $c['type'], $c['id']]);
        if ($rows) {
            db_query("DELETE FROM interactions WHERE type = 'follow' AND coordinator_id = ? AND user_type = ? AND user_id = ?",
                [$kid, $c['type'], $c['id']]);
            return false;
        }
        db_query("INSERT INTO interactions (type, user_type, user_id, coordinator_id, created_at, updated_at) VALUES ('follow',?,?,?,NOW(),NOW())",
            [$c['type'], $c['id'], $kid]);
        return true;
    });
    json_response(
        ['coordinator_id' => $kid, 'is_following' => $now, 'follower_count' => follower_count($kid)],
        $now ? 'You are now following ' . $k['full_name'] : 'You unfollowed ' . $k['full_name']
    );
});
