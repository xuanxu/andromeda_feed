# Andromeda feed

This is the code for a bot posting recent scientific papers and pics from the Andromeda Galaxy (M31)

You can get updates following [@M31Andromeda](https://m31andromeda.bsky.social) at Bluesky (only arXiv updates by now, APOD coming soon)

## Find poems about Andromeda

Run `bundle exec rake andromeda:update_poems` to search [PoetryDB](https://poetrydb.org/) for the whole word “Andromeda” in titles or verse. This prints the title, author and a link to the full text for each match. Previewing needs no credentials and publishes nothing.

To share the matches, pass one destination using the same credentials as the paper feed. For example, `bundle exec rake 'andromeda:update_poems[bluesky]'` posts the title, author and link to Bluesky. The other destinations are `mastodon` and `x`.

The task runs on demand. Keep `tmp/posted_poems` between runs to skip works already shared on each destination. A failed post can be retried by running the same command again. A fresh checkout has no posting history.

Run the offline tests with `bundle exec ruby test/poetry_test.rb`.

