// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - OUR OWN small worker thread pool with the interface the GPL file physics/quadtree.cpp uses
// (progschj::ThreadPool: enqueue returning a std::future, a bounded queue that answers would_block when full,
// wait_until_empty and wait_until_nothing_in_flight). Written from that use only; the VPX third-party header has
// another licence and is never opened or copied.
#pragma once
#include <exception>
#include <functional>
#include <future>
#include <type_traits>
#ifndef __EMSCRIPTEN__
#include <condition_variable>
#include <memory>
#include <mutex>
#include <queue>
#include <thread>
#include <vector>
#endif

namespace progschj
{

// thrown (through the future) when the queue is full: the caller builds the node on its own thread
class would_block : public std::exception
{
public:
   const char *what() const noexcept override { return "thread pool queue full"; }
};

#ifdef __EMSCRIPTEN__
// TPS web: the web build has no threads (threads=no): every task runs right away in the caller thread
// and the returned future is already ready. Same interface as the threaded pool below.
class ThreadPool
{
public:
   explicit ThreadPool(const size_t) {}

   template <class F, class... Args>
   auto enqueue(F &&f, Args &&...args) -> std::future<typename std::invoke_result<F, Args...>::type>
   {
      using R = typename std::invoke_result<F, Args...>::type;
      std::packaged_task<R()> task(std::bind(std::forward<F>(f), std::forward<Args>(args)...));
      std::future<R> res = task.get_future();
      task(); // run now, on this thread (errors are carried by the future)
      return res;
   }

   void wait_until_empty() {}
   void wait_until_nothing_in_flight() {}
};
#else
class ThreadPool
{
public:
   explicit ThreadPool(const size_t threads) : m_maxQueue(1024)
   {
      const size_t n = threads > 0 ? threads : 1;
      m_workers.reserve(n);
      for (size_t i = 0; i < n; i++)
         m_workers.emplace_back([this] { worker(); });
   }

   ~ThreadPool()
   {
      {
         const std::lock_guard<std::mutex> lock(m_mutex);
         m_stop = true;
      }
      m_cv.notify_all();
      for (std::thread &t : m_workers)
         if (t.joinable())
            t.join();
   }

   template <class F, class... Args>
   auto enqueue(F &&f, Args &&...args) -> std::future<typename std::invoke_result<F, Args...>::type>
   {
      using R = typename std::invoke_result<F, Args...>::type;
      auto task = std::make_shared<std::packaged_task<R()>>(std::bind(std::forward<F>(f), std::forward<Args>(args)...));
      std::future<R> res = task->get_future();
      {
         const std::lock_guard<std::mutex> lock(m_mutex);
         if (m_queue.size() >= m_maxQueue) // full: do not block the caller (a worker may be the caller)
         {
            std::promise<R> p;
            try
            {
               throw would_block();
            }
            catch (...)
            {
               p.set_exception(std::current_exception());
            }
            return p.get_future();
         }
         m_queue.emplace([task] { (*task)(); });
      }
      m_cv.notify_one();
      return res;
   }

   // Waits until every queued task has been taken by a worker
   void wait_until_empty()
   {
      std::unique_lock<std::mutex> lock(m_mutex);
      m_cvDone.wait(lock, [this] { return m_queue.empty(); });
   }

   // Waits until every queued task has been taken AND every worker is idle again
   void wait_until_nothing_in_flight()
   {
      std::unique_lock<std::mutex> lock(m_mutex);
      m_cvDone.wait(lock, [this] { return m_queue.empty() && m_active == 0; });
   }

private:
   void worker()
   {
      for (;;)
      {
         std::function<void()> task;
         {
            std::unique_lock<std::mutex> lock(m_mutex);
            m_cv.wait(lock, [this] { return m_stop || !m_queue.empty(); });
            if (m_stop && m_queue.empty())
               return;
            task = std::move(m_queue.front());
            m_queue.pop();
            m_active++;
         }
         try
         {
            task();
         }
         catch (...)
         {
            // errors are carried by the task's future
         }
         {
            const std::lock_guard<std::mutex> lock(m_mutex);
            m_active--;
         }
         m_cvDone.notify_all();
      }
   }

   std::vector<std::thread> m_workers;
   std::queue<std::function<void()>> m_queue;
   std::mutex m_mutex;
   std::condition_variable m_cv;
   std::condition_variable m_cvDone;
   size_t m_active = 0;
   size_t m_maxQueue;
   bool m_stop = false;
};
#endif

} // namespace progschj
